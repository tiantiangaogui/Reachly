import json, urllib.request, urllib.error, ssl, struct, zlib, sys

CLOUD = "abryxtbg"
PRESET = "ml_default"

def png_bytes(w=8,h=8):
    def chunk(t,d):
        c=t+d
        return struct.pack(">I",len(d))+c+struct.pack(">I",zlib.crc32(c)&0xffffffff)
    raw=b""
    for y in range(h):
        raw+=b"\x00"+bytes([200,60,60,255])*w
    return (b"\x89PNG\r\n\x1a\n"
            +chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,6,0,0,0))
            +chunk(b"IDAT",zlib.compress(raw))
            +chunk(b"IEND",b""))

BOUND="----probe7f3a"
png=png_bytes()
body=b""
def field(name,value):
    global body
    body+=(f"--{BOUND}\r\nContent-Disposition: form-data; name=\"{name}\"\r\n\r\n{value}\r\n").encode()
field("upload_preset",PRESET)
field("folder","reachly/avatars")
body+=(f"--{BOUND}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"probe.png\"\r\nContent-Type: image/png\r\n\r\n").encode()
body+=png+b"\r\n"+f"--{BOUND}--\r\n".encode()

url=f"https://api.cloudinary.com/v1_1/{CLOUD}/image/upload"
req=urllib.request.Request(url,data=body,method="POST",
    headers={"Content-Type":f"multipart/form-data; boundary={BOUND}"})
ctx=ssl.create_default_context()
try:
    with urllib.request.urlopen(req,timeout=60,context=ctx) as r:
        d=json.loads(r.read().decode())
        print("HTTP",r.status)
        print("PUBLIC_ID:",d.get("public_id"))
        print("SECURE_URL:",d.get("secure_url"))
        print("FOLDER:",d.get("folder"))
        print("BYTES:",d.get("bytes"))
except urllib.error.HTTPError as e:
    print("HTTP",e.code)
    print(e.read().decode()[:800])
except Exception as e:
    print("ERR",type(e).__name__,e)
