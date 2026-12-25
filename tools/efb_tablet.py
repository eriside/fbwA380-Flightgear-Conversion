"""EFB auf dem Tablet: gibt nur die EFB-Seiten im eigenen WLAN weiter, mit PIN. FlightGear selbst bleibt auf 127.0.0.1.  GPLv3
Aufruf: python efb_tablet.py [Port]   (Beenden: Fenster schliessen oder Strg+C)"""
import hmac,http.client,ipaddress,os,re,secrets,socket,sys,threading,time
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
from urllib.parse import parse_qs
PORT=int(sys.argv[1]) if len(sys.argv)>1 else 8090
FG=('127.0.0.1',int(os.environ.get('EFB_FG_PORT','8080')))
WEB=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','A380X','EFB')
FILES={'/index.html':'text/html','/efb.css':'text/css','/efb.js':'text/javascript','/charts.js':'text/javascript','/cabin.js':'text/javascript','/load.js':'text/javascript'}
GET_OK=re.compile(r'/json/sim/model/a380x/efb/(state|failures|checklists|load)|/fg-home/Export/A380X-simbrief\.xml')
STORE=os.path.join(os.environ.get('EFB_STORE') or os.path.join(os.environ.get('LOCALAPPDATA') or os.path.expanduser('~'),'A380X-EFB'),'tablet.txt')
def keys():   # PIN und Schluessel bleiben gleich, damit das Tablet angemeldet bleibt; Datei loeschen = alle Geraete abmelden
    try:
        with open(STORE) as f:a=f.read().split()
        if len(a)==2 and re.fullmatch(r'\d{6}',a[0]) and len(a[1])>=40:return a
    except OSError:pass
    a=[f'{secrets.randbelow(10**6):06d}',secrets.token_urlsafe(32)];os.makedirs(os.path.dirname(STORE),exist_ok=True)
    with open(STORE,'w') as f:f.write('\n'.join(a))
    return a
PIN,KEY=keys();lock=threading.Lock();fails=[0,0.0]
LOGIN='''<!DOCTYPE html><html lang="de"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>A380X EFB</title><body style="background:#171e2c;color:#e6ebf3;font:18px sans-serif;display:grid;place-items:center;height:90vh"><form method="post" action="/login"><h2>A380X EFB</h2><p>%s</p><input name="pin" inputmode="numeric" autocomplete="off" maxlength="6" autofocus aria-label="PIN" style="font-size:28px;width:7em;padding:8px"> <button style="font-size:22px;padding:10px 18px">OK</button></form>'''
class H(BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1';timeout=30
    def log_message(self,*a):pass
    def out(self,code,body=b'',ctype='text/plain',**hd):
        if isinstance(body,str):body=body.encode()
        self.send_response(code);self.send_header('Content-Type',ctype+'; charset=utf-8');self.send_header('Content-Length',str(len(body)));self.send_header('Cache-Control','no-store');self.send_header('X-Frame-Options','DENY')
        for k,v in hd.items():self.send_header(k.replace('_','-'),v)
        self.end_headers();self.wfile.write(body)
    def local(self):
        a=ipaddress.ip_address(self.client_address[0]);return a.is_private or a.is_loopback
    def auth(self):
        m=re.search(r'(?:^|;\s*)efb=([\w-]+)',self.headers.get('Cookie',''));return bool(m) and hmac.compare_digest(m[1],KEY)
    def fg(self,method,path,body=None):
        try:
            c=http.client.HTTPConnection(*FG,timeout=10);c.request(method,path,body,{'Content-Type':'application/json'} if body is not None else {});r=c.getresponse();d=r.read();c.close()
            self.out(r.status,d,(r.getheader('Content-Type') or 'text/plain').split(';')[0])
        except OSError:self.out(502,'FlightGear laeuft nicht')
    def do_GET(self):
        if not self.local():return self.out(403)
        p=self.path.split('?')[0]
        if not self.auth():return self.out(200,LOGIN%'PIN aus dem Fenster am PC eingeben','text/html') if p in('/','/index.html') else self.out(401)
        if p=='/':return self.out(302,Location='/index.html')
        if p in FILES:
            with open(os.path.join(WEB,p[1:]),'rb') as f:return self.out(200,f.read(),FILES[p])
        if GET_OK.fullmatch(p):return self.fg('GET',p)
        self.out(404)
    def do_POST(self):
        self.close_connection=True
        if not self.local():return self.out(403)
        n=int(self.headers.get('Content-Length') or 0)
        if not 0<=n<=65536:return self.out(413)
        if self.path=='/login':
            pin=parse_qs(self.rfile.read(min(n,200)).decode('latin1')).get('pin',[''])[0].strip()
            with lock:
                if time.time()<fails[1]:return self.out(429,LOGIN%'Zu viele Versuche, bitte eine Minute warten','text/html')
                if not hmac.compare_digest(pin.encode(),PIN.encode()):
                    fails[0]+=1
                    if fails[0]%5==0:fails[1]=time.time()+60
                    return self.out(403,LOGIN%'Falsche PIN','text/html')
                fails[0]=0
            return self.out(303,Location='/index.html',Set_Cookie=f'efb={KEY}; HttpOnly; SameSite=Strict; Path=/; Max-Age=31536000')
        if not self.auth():return self.out(401)
        if self.path!='/run.cgi?value=a380x-efb':return self.out(404)
        self.fg('POST',self.path,self.rfile.read(n))
def ip():
    s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
    try:s.connect(('192.0.2.1',9));return s.getsockname()[0]   # sends nothing, only asks for the own address
    except OSError:return '<IP-Adresse des PCs>'
    finally:s.close()
class Srv(ThreadingHTTPServer):allow_reuse_address=False;daemon_threads=True
if __name__=='__main__':
    try:s=Srv(('0.0.0.0',PORT),H)
    except OSError as e:sys.exit(f'Port {PORT} ist belegt: {e}')
    print(f'\n  A380X EFB fuer das Tablet\n\n  Adresse:  http://{ip()}:{PORT}\n  PIN:      {PIN}  (nur beim ersten Mal)\n\n  Tablet und PC muessen im selben WLAN sein. Fenster offen lassen, zum Beenden schliessen.\n',flush=True)
    try:s.serve_forever()
    except KeyboardInterrupt:pass
