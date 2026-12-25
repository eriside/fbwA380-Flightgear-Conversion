// Translates the FlyByWire React instrument pages (TSX) to Nasal. GPLv3
// usage: node tsx2nas.js <dir of typescript package> <instruments/src dir> <out.nas> <entry.tsx>...
const path = require('path'), fs = require('fs'); const ts = require(path.join(process.argv[2], 'typescript')); const root = path.resolve(process.argv[3]); const K = ts.SyntaxKind;
const warn = new Set(); const files = new Map(); const order = [];
const RES = new Set(['func','var','and','or','if','else','elsif','for','foreach','forindex','while','return','break','continue','nil','me','arg','parents','size','keys','num','append','int','globals']);
const id = n => RES.has(n) ? n + '_' : n;
const modName = f => path.relative(root, f).replace(/\.(tsx?|js)$/, '').replace(/^SD[\\/]Pages[\\/]/, '').replace(/elements[\\/]/, '').replace(/[^A-Za-z0-9]+/g, '_');
function resolve(from, spec) { let b; if (spec.startsWith('@instruments/common/')) b = path.join(root, 'Common', spec.slice(20)); else if (spec.startsWith('.')) b = path.resolve(path.dirname(from), spec); else return null; for (const e of ['.tsx', '.ts', '/index.tsx']) if (fs.existsSync(b + e)) return b + e; return null; }
const SKIP = /Common[\\/](simVars|arinc429)|types\.tsx$/;
function load(f) {
  if (files.has(f)) return files.get(f); let src = fs.readFileSync(f, 'utf8');
  if (f.endsWith('FuelPage.tsx')) { const m = {}; for (const x of src.matchAll(/\b(set\w+)\(\s*SimVar\.GetSimVarValue\((['"][^'"]+['"]),\s*'Bool'\)\s*===\s*0,?\s*\)/g)) m[x[1]] = x[2]; src = src.replace(/const \[(\w+), (\w+)\] = useState\(false\);/g, (a, v, s) => m[s] ? `const ${v} = useSimVar(${m[s]}, 'Bool')[0] === 0;` : a); src = src.replace(/  useInterval\([\s\S]*?\n  \);\n/, ''); }
  const sf = ts.createSourceFile(f, src, ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX); const m = { f, sf, name: modName(f), imports: {}, top: new Set(), out: [] }; files.set(f, m);
  for (const s of sf.statements) {
    if (ts.isImportDeclaration(s) && s.importClause) { const t = resolve(f, s.moduleSpecifier.text); if (t && !SKIP.test(t)) { const o = load(t); const c = s.importClause; if (c.name) m.imports[c.name.text] = () => o.name + '_' + (o.def || c.name.text); if (c.namedBindings && ts.isNamedImports(c.namedBindings)) for (const e of c.namedBindings.elements) m.imports[e.name.text] = () => o.name + '_' + (e.propertyName || e.name).text; } }
    if (ts.isVariableStatement(s)) for (const d of s.declarationList.declarations) if (ts.isIdentifier(d.name)) m.top.add(d.name.text);
    if (ts.isFunctionDeclaration(s) || ts.isEnumDeclaration(s)) if (s.name) m.top.add(s.name.text);
    if (ts.isExportAssignment(s) && ts.isIdentifier(s.expression)) m.def = s.expression.text;
  }
  order.push(m); return m;
}
let M, scopes, tmp = 0;
const q = s => '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '\\n').replace(/\u00a0/g, ' ') + '"';
const local = n => scopes.some(s => s.has(n));
function name(n) { if (n === 'undefined' || n === 'null') return 'nil'; if (n === 'Infinity') return '1e30'; if (local(n)) return id(n); if (M.imports[n]) return M.imports[n](); if (M.top.has(n)) return M.name + '_' + n; return 'JS_' + n; }
const isStr = e => { e = strip(e); if (ts.isStringLiteral(e) || ts.isNoSubstitutionTemplateLiteral(e) || ts.isTemplateExpression(e)) return true; if (ts.isBinaryExpression(e) && e.operatorToken.kind === K.PlusToken) return isStr(e.left) || isStr(e.right); if (ts.isCallExpression(e) && ts.isPropertyAccessExpression(e.expression) && ['toFixed', 'toString', 'padStart', 'join'].includes(e.expression.name.text)) return true; if (ts.isConditionalExpression(e)) return isStr(e.whenTrue) || isStr(e.whenFalse); if (ts.isIdentifier(e)) return strs.has(e.text); return false; };
let strs = new Set();
function strip(e) { while (ts.isParenthesizedExpression(e) || ts.isAsExpression(e) || ts.isNonNullExpression(e) || (ts.isSatisfiesExpression && ts.isSatisfiesExpression(e))) e = e.expression; return e; }
const isJsx = e => { e = strip(e); return ts.isJsxElement(e) || ts.isJsxSelfClosingElement(e) || ts.isJsxFragment(e); };
const bad = n => { warn.add(M.name + ': ' + K[n.kind] + ' ' + n.getText().slice(0, 90).replace(/\s+/g, ' ')); return 'nil'; };
const OPS = { [K.EqualsEqualsEqualsToken]: '==', [K.ExclamationEqualsEqualsToken]: '!=', [K.EqualsEqualsToken]: '==', [K.ExclamationEqualsToken]: '!=', [K.LessThanToken]: '<', [K.GreaterThanToken]: '>', [K.LessThanEqualsToken]: '<=', [K.GreaterThanEqualsToken]: '>=', [K.PlusToken]: '+', [K.MinusToken]: '-', [K.AsteriskToken]: '*', [K.SlashToken]: '/', [K.AmpersandAmpersandToken]: 'and', [K.BarBarToken]: 'or', [K.EqualsToken]: '=', [K.PlusEqualsToken]: '+=', [K.MinusEqualsToken]: '-=' };
function ex(e) {
  e = strip(e);
  if (ts.isIdentifier(e)) return name(e.text);
  if (ts.isNumericLiteral(e)) return String(Number(e.text));
  if (ts.isStringLiteral(e) || ts.isNoSubstitutionTemplateLiteral(e)) return q(e.text);
  switch (e.kind) { case K.TrueKeyword: return '1'; case K.FalseKeyword: return '0'; case K.NullKeyword: return 'nil'; }
  if (ts.isTemplateExpression(e)) return '(' + [q(e.head.text), ...e.templateSpans.flatMap(s => ['JSstr(' + ex(s.expression) + ')', q(s.literal.text)])].filter(x => x !== '""').join(' ~ ') + (e.templateSpans.length ? '' : '') + ')';
  if (ts.isPrefixUnaryExpression(e)) { if (e.operator === K.PlusPlusToken) return ex(e.operand) + ' += 1'; return (e.operator === K.ExclamationToken ? '!' : e.operator === K.MinusToken ? '-' : '') + '(' + ex(e.operand) + ')'; }
  if (ts.isPostfixUnaryExpression(e)) return ex(e.operand) + (e.operator === K.PlusPlusToken ? ' += 1' : ' -= 1');
  if (ts.isConditionalExpression(e)) return '(' + ex(e.condition) + ' ? ' + ex(e.whenTrue) + ' : ' + ex(e.whenFalse) + ')';
  if (ts.isBinaryExpression(e)) {
    const k = e.operatorToken.kind, l = ex(e.left), r = ex(e.right);
    if (k === K.PlusToken && isStr(e)) return '(JSstr(' + l + ') ~ JSstr(' + r + '))'; if (k === K.PlusEqualsToken && (isStr(e.right) || isStr(e.left))) return l + ' = ' + l + ' ~ ' + r; if (k === K.PercentToken) return 'JSmod(' + l + ', ' + r + ')'; if (k === K.QuestionQuestionToken) return '(' + l + ' != nil ? ' + l + ' : ' + r + ')'; if (k === K.AsteriskAsteriskToken) return 'math.pow(' + l + ', ' + r + ')'; if (k === K.AmpersandAmpersandToken && isJsx(e.right)) return '(' + l + ' ? ' + r + ' : nil)';
    if (k === K.EqualsToken && ts.isArrayLiteralExpression(e.left) && e.left.elements.length === 1) return ex(e.left.elements[0]) + ' = (' + r + ')[0]';
    if (k === K.InKeyword) return 'contains(' + r + ', ' + l + ')'; if (!OPS[k]) return bad(e); const a = k === K.EqualsToken || k === K.PlusEqualsToken || k === K.MinusEqualsToken; if (k === K.EqualsEqualsEqualsToken || k === K.ExclamationEqualsEqualsToken) return '(' + l + ' ' + OPS[k] + ' ' + r + ')'; return a ? l + ' ' + OPS[k] + ' ' + r : '(' + l + ' ' + OPS[k] + ' ' + r + ')';
  }
  if (ts.isArrayLiteralExpression(e)) { if (e.elements.some(ts.isSpreadElement)) return 'JScat(' + e.elements.map(x => ts.isSpreadElement(x) ? ex(x.expression) : '[' + ex(x) + ']').join(', ') + ')'; return '[' + e.elements.map(ex).join(', ') + ']'; }
  if (ts.isObjectLiteralExpression(e)) return obj(e);
  if (ts.isPropertyAccessExpression(e)) { const n = e.name.text; if (ts.isIdentifier(e.expression) && e.expression.text === 'Math') return n === 'PI' ? 'math.pi' : 'JSM_' + n; if (n === 'length') return 'size(' + ex(e.expression) + ')'; const o = ex(e.expression); return e.questionDotToken ? '(' + o + ' == nil ? nil : ' + o + '["' + n + '"])' : o + '["' + n + '"]'; }
  if (ts.isElementAccessExpression(e)) { const a = e.argumentExpression; const post = ts.isPostfixUnaryExpression(a); return ex(e.expression) + '[' + (post ? '((' + ex(a) + ')' + (a.operator === K.PlusPlusToken ? ' - 1)' : ' + 1)') : ex(a)) + ']'; }
  if (ts.isCallExpression(e)) return call(e);
  if (ts.isArrowFunction(e) || ts.isFunctionExpression(e)) return fn(e);
  if (ts.isJsxElement(e) || ts.isJsxSelfClosingElement(e) || ts.isJsxFragment(e)) return jsx(e);
  return bad(e);
}
function obj(e) { let parts = [], cur = []; for (const p of e.properties) { if (ts.isSpreadAssignment(p)) { if (cur.length) parts.push('{ ' + cur.join(', ') + ' }'); cur = []; parts.push(ex(p.expression)); } else if (ts.isShorthandPropertyAssignment(p)) cur.push(q(p.name.text) + ': ' + name(p.name.text)); else if (ts.isPropertyAssignment(p)) { let k = p.name; const kk = ts.isComputedPropertyName(k) ? null : k.text; if (kk === null) { parts.push('JSobj(' + ex(k.expression) + ', ' + ex(p.initializer) + ')'); } else cur.push(q(kk) + ': ' + ex(p.initializer)); } else bad(p); } if (cur.length || !parts.length) parts.push('{ ' + cur.join(', ') + ' }'); return parts.length === 1 ? parts[0] : 'JSmerge(' + parts.join(', ') + ')'; }
const METH = { toFixed: 'JSfix', toString: 'JSstr', map: 'JSmap', filter: 'JSfilter', reduce: 'JSreduce', some: 'JSsome', every: 'JSevery', includes: 'JSincl', split: 'JSsplit', join: 'JSjoin', padStart: 'JSpad', slice: 'JSslice', concat: 'JScat', push: 'append', fill: 'JSfill', find: 'JSfind', indexOf: 'JSidx', trim: 'JStrim' };
function call(e) {
  const c = strip(e.expression), a = e.arguments.map(ex);
  if (ts.isIdentifier(c)) { const n = c.text; if (n === 'useSimVar') return '[SVAR(' + a[0] + '), nil]'; if (n === 'useArinc429Var') return 'ARINC(' + a[0] + ')'; if (n === 'useSimVarList') return 'SVARS(' + a[0] + ')'; if (n === 'memo' || n === 'forwardRef') return a[0]; if (n === 'usePersistentSetting') return '["1", nil]'; }
  if (ts.isPropertyAccessExpression(c)) { const n = c.name.text; if (ts.isIdentifier(c.expression)) { if (c.expression.text === 'Math') return (n === 'abs' || n === 'cos' || n === 'sin' ? 'math.' + n : 'JSM_' + n) + '(' + a.join(', ') + ')'; if (c.expression.text === 'React') return a[0]; if (c.expression.text === 'NXUnits') return n === 'kgToUser' ? a[0] : '"KG"'; if (c.expression.text === 'Array' && n === 'from') return 'JSfrom(' + a.join(', ') + ')'; } if (METH[n]) return METH[n] + '(' + [ex(c.expression), ...a].join(', ') + ')'; return ex(c.expression) + '.' + n + '(' + a.join(', ') + ')'; }
  return ex(c) + '(' + a.join(', ') + ')';
}
function bind(p, src, out, sc) {      // destructuring -> list of "var x = ..."
  if (ts.isIdentifier(p)) { sc.add(p.text); out.push('var ' + id(p.text) + ' = ' + src + ';'); return; }
  if (ts.isArrayBindingPattern(p)) { const t = 'd' + (++tmp) + '_'; out.push('var ' + t + ' = ' + src + ';'); p.elements.forEach((x, i) => { if (!ts.isOmittedExpression(x)) bind(x.name, t + '[' + i + ']', out, sc); }); return; }
  for (const x of p.elements) { if (x.dotDotDotToken) { bind(x.name, src, out, sc); continue; } const k = (x.propertyName || x.name).text; let v = src + '["' + k + '"]'; if (x.initializer) v = 'JSdef(' + v + ', ' + ex(x.initializer) + ')'; bind(x.name, v, out, sc); }
}
function fn(e) {
  const sc = new Set(); scopes.push(sc); const pre = []; const ps = e.parameters.map((p, i) => { if (ts.isIdentifier(p.name)) { sc.add(p.name.text); if (p.initializer) pre.push('if (' + id(p.name.text) + ' == nil) ' + id(p.name.text) + ' = ' + ex(p.initializer) + ';'); return id(p.name.text) + '=nil'; } const t = 'p' + i + '_'; bind(p.name, t, pre, sc); return t + '=nil'; });
  let body; if (ts.isBlock(e.body)) body = pre.join(' ') + block(e.body); else body = pre.join(' ') + ' return ' + ex(e.body) + ';'; scopes.pop(); return 'func(' + ps.join(', ') + ') { ' + body + ' }';
}
function hoist(stmts, sc) { for (const s of stmts) { if (ts.isVariableStatement(s)) for (const d of s.declarationList.declarations) { const w = n => { if (ts.isIdentifier(n)) sc.add(n.text); else n.elements.forEach(x => !ts.isOmittedExpression(x) && w(x.name)); }; w(d.name); } if (ts.isFunctionDeclaration(s) && s.name) sc.add(s.name.text); } }
function block(b) { const sc = new Set(); scopes.push(sc); hoist(b.statements, sc); const r = b.statements.map(st).join('\n  '); scopes.pop(); return r; }
const body = s => ts.isBlock(s) ? block(s) : st(s);
function st(s) {
  if (ts.isVariableStatement(s)) return s.declarationList.declarations.map(d => decl(d)).join(' ');
  if (ts.isExpressionStatement(s)) return ex(s.expression) + ';';
  if (ts.isReturnStatement(s)) return 'return ' + (s.expression ? ex(s.expression) : 'nil') + ';';
  if (ts.isIfStatement(s)) return 'if (' + ex(s.expression) + ') { ' + body(s.thenStatement) + ' }' + (s.elseStatement ? ' else { ' + body(s.elseStatement) + ' }' : '');
  if (ts.isBlock(s)) return block(s);
  if (ts.isFunctionDeclaration(s)) return 'var ' + id(s.name.text) + ' = ' + fn(s) + ';';
  if (ts.isForStatement(s)) { const sc = new Set(); scopes.push(sc); let i = ''; if (s.initializer && ts.isVariableDeclarationList(s.initializer)) i = s.initializer.declarations.map(d => decl(d)).join(' '); const r = i + ' for (; ' + (s.condition ? ex(s.condition) : '1') + '; ' + (s.incrementor ? ex(s.incrementor) : '') + ') { ' + body(s.statement) + ' }'; scopes.pop(); return r; }
  if (ts.isForOfStatement(s)) { const sc = new Set(); scopes.push(sc); const o = []; const t = 'e' + (++tmp) + '_'; bind(s.initializer.declarations[0].name, t, o, sc); const r = 'foreach (var ' + t + '; ' + ex(s.expression) + ') { ' + o.join(' ') + ' ' + body(s.statement) + ' }'; scopes.pop(); return r; }
  if (ts.isSwitchStatement(s)) { const t = 's' + (++tmp) + '_'; let r = 'var ' + t + ' = ' + ex(s.expression) + '; ', conds = [], first = true, tail = ''; for (const c of s.caseBlock.clauses) { if (ts.isCaseClause(c)) conds.push(t + ' == ' + ex(c.expression)); if (!c.statements.length && ts.isCaseClause(c)) continue; const sc = new Set(); scopes.push(sc); hoist(c.statements, sc); const b = c.statements.filter(x => !ts.isBreakStatement(x)).map(st).join(' '); scopes.pop(); if (ts.isDefaultClause(c)) { tail = b; conds = []; continue; } r += (first ? 'if (' : ' elsif (') + conds.join(' or ') + ') { ' + b + ' }'; first = false; conds = []; } return r + (tail ? (first ? tail : ' else { ' + tail + ' }') : ''); }
  if (ts.isTypeAliasDeclaration(s) || ts.isInterfaceDeclaration(s) || ts.isEmptyStatement(s)) return ''; if (ts.isBreakStatement(s)) return 'break;'; if (ts.isContinueStatement(s)) return 'continue;';
  return bad(s);
}
function decl(d) { const sc = scopes[scopes.length - 1]; if (ts.isIdentifier(d.name)) { sc.add(d.name.text); if ((d.type && d.type.kind === K.StringKeyword) || (d.initializer && isStr(d.initializer))) strs.add(d.name.text); return 'var ' + id(d.name.text) + ' = ' + (d.initializer ? ex(d.initializer) : 'nil') + ';'; } const o = []; bind(d.name, ex(d.initializer), o, sc); return o.join(' '); }
function kids(cs) { const o = []; for (const c of cs) { if (ts.isJsxText(c)) { if (c.containsOnlyTriviaWhiteSpaces) continue; const L = c.text.split('\n'); const t = L.map((l, i) => (i ? l.replace(/^\s+/, '') : l)).map((l, i) => i < L.length - 1 ? l.replace(/\s+$/, '') : l).filter(x => x !== '').join(' ').replace(/&nbsp;/g, ' ').replace(/&deg;/g, '°').replace(/&amp;/g, '&'); if (t !== '') o.push(q(t)); } else if (ts.isJsxExpression(c)) { if (c.expression) o.push(ex(c.expression)); } else o.push(jsx(c)); } return '[' + o.join(', ') + ']'; }
function jsx(e) {
  if (ts.isJsxFragment(e)) return kids(e.children); const op = ts.isJsxElement(e) ? e.openingElement : e; const tag = op.tagName.getText(); let parts = [], cur = [];
  for (const a of op.attributes.properties) { if (ts.isJsxSpreadAttribute(a)) { if (cur.length) parts.push('{ ' + cur.join(', ') + ' }'); cur = []; parts.push(ex(a.expression)); continue; } const n = a.name.getText(); if (n === 'ref' || n === 'key') continue; cur.push(q(n) + ': ' + (!a.initializer ? '1' : ts.isJsxExpression(a.initializer) ? ex(a.initializer.expression) : q(a.initializer.text))); }
  if (ts.isJsxElement(e)) cur.push('"children": ' + kids(e.children)); if (cur.length || !parts.length) parts.push('{ ' + cur.join(', ') + ' }'); const p = parts.length === 1 ? parts[0] : 'JSmerge(' + parts.join(', ') + ')';
  return /^[a-z]/.test(tag) ? 'N("' + tag + '", ' + p + ')' : 'N(' + (tag.includes('.') ? (warn.add(tag), 'nil') : name(tag)) + ', ' + p + ')';
}
const entries = process.argv.slice(5).map(x => load(path.resolve(root, x))); let out = '# Generated by tools/tsx2nas.js from the FlyByWire A380X instrument sources (GPLv3). Do not edit.\n# https://github.com/flybywiresim/aircraft  fbw-a380x/src/systems/instruments/src\n';
for (const m of order) { M = m; scopes = []; strs = new Set(); out += '\n# ' + path.relative(root, m.f).replace(/\\/g, '/') + '\n';
  for (const s of m.sf.statements) {
    if (ts.isVariableStatement(s)) for (const d of s.declarationList.declarations) { if (!ts.isIdentifier(d.name)) { bad(d); continue; } if (d.initializer) out += 'var ' + m.name + '_' + d.name.text + ' = ' + ex(d.initializer) + ';\n'; }
    else if (ts.isFunctionDeclaration(s) && s.body) out += 'var ' + m.name + '_' + s.name.text + ' = ' + fn(s) + ';\n';
    else if (ts.isEnumDeclaration(s)) { let v = 0; out += 'var ' + m.name + '_' + s.name.text + ' = { ' + s.members.map(x => { let r; if (x.initializer) { r = ex(x.initializer); if (ts.isNumericLiteral(x.initializer)) v = Number(x.initializer.text) + 1; } else r = String(v++); return q(x.name.text) + ': ' + r; }).join(', ') + ' };\n'; }
  } }
out = out.replace(/JS_Number\.isFinite/g, 'JS_isFinite').replace(/JS_Number\["NEGATIVE_INFINITY"\]/g, '-1e30').replace(/JS_Number\["POSITIVE_INFINITY"\]/g, '1e30'); fs.writeFileSync(process.argv[4], out); console.log('modules', order.length, 'bytes', out.length); const un = [...new Set(out.match(/\bJS_\w+/g) || [])]; console.log('unresolved', un.join(' ')); console.log([...warn].join('\n'));
