import sys;sys.set_int_max_str_digits(0)
import gzip, qrcode, datetime
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import hashes, serialization
from cryptography import x509
from cryptography.x509.oid import NameOID
key=rsa.generate_private_key(public_exponent=65537,key_size=2048)
name=x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,'TEST ONLY - not UIDAI')])
cert=x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key()).serial_number(1).not_valid_before(datetime.datetime(2025,1,1)).not_valid_after(datetime.datetime(2035,1,1)).sign(key,hashes.SHA256())
open('testcert.pem','wb').write(cert.public_bytes(serialization.Encoding.PEM))
f=['V2','0','452120190312101530123','Lakshmi Nair','12-03-1990','F','W/O Suresh Kumar','Kollam','Near Kerala Bank','Thekkethil House','Chenamkara','690524','Thevalakkara','Kerala','','Kollam','Thevalakkara']
body=b'\xff'.join(x.encode() for x in f)+b'\xff'+bytes([0xff,0x4f,0xff,0x51])+bytes(range(256))*2
sig=key.sign(body,padding.PKCS1v15(),hashes.SHA256())
for nm,data in [('qr-good.png',body+sig),('qr-bad.png',body+bytes(256))]:
    d=str(int.from_bytes(gzip.compress(data,9),'big'));q=qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_M,border=4,box_size=6);q.add_data(d,optimize=0);q.make(fit=True);q.make_image().save(nm)
print('ok')
