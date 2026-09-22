import json, urllib.request, urllib.error, struct, zlib, time

CLOUD, PRESET, FOLDER = "abryxtbg", "ml_default", "reachly/avatars"

def png(quad, w=64, h=64):
    rows=[]
    for y in range(h):
        row=bytearray([0])
        for x in range(w):
            if y<h//2: c = (255,40,40) if x<w//2 else (40,220,80)
            else:      c = (50,90,255) if x<w//2 else (255,210,40)
            if not quad: c = (10,10,10)
            row += bytes(c)
        rows.append(bytes(row))
    raw=b"".join(rows)
    def ch(t,d):
        c=t+d
        return struct.pack(">I",len(d))+c+struct.pack(">I",zlib.crc32(c)&0xffffffff)
    ihdr=struct.pack(">IIBBBBB",w,h,8,2,0,0,0)
    return b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",ihdr)+ch(b"IDAT",zlib.compress(raw))+ch(b"IEND",b"")

def upload(data, filename, public_id=None):
    B="----probe%d"%time.time_ns()
    parts=[]
    def field(k,v): parts.append((f"--{B}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n").encode())
    field("upload_preset",PRESET); field("folder",FOLDER)
    if public_id: field("public_id",public_id)
    body=b"".join(parts)
    body+=(f"--{B}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{filename}\"\r\nContent-Type: image/png\r\n\r\n").encode()
    body+=data+b"\r\n"+f"--{B}--\r\n".encode()
    req=urllib.request.Request(f"https://api.cloudinary.com/v1_1/{CLOUD}/image/upload",data=body,method="POST",
        headers={"Content-Type":f"multipart/form-data; boundary={B}"})
    try:
        with urllib.request.urlopen(req,timeout=60) as r:
            d=json.loads(r.read().decode())
            return r.status, d.get("public_id"), d.get("version"), d.get("width"), d.get("height"), d.get("bytes"), d.get("secure_url")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:200], None,None,None,None,None

print("=== 场景 1：固定 public_id，连传两张不同的图 ===")
s,p,v,w,h,b,u = upload(png(True), "avatar.png", "collision_probe")
print(f"  第1张(彩色) HTTP {s} public_id={p} version={v} {w}x{h} bytes={b}")
print(f"    url={u}")
time.sleep(1)
s2,p2,v2,w2,h2,b2,u2 = upload(png(False), "avatar.png", "collision_probe")
print(f"  第2张(纯黑) HTTP {s2} public_id={p2} version={v2} {w2}x{h2} bytes={b2}")
print(f"    url={u2}")
print(f"  → version 是否变化: {v != v2}   url 是否变化: {u != u2}")

print()
print("=== 场景 2：唯一 public_id（加时间戳）===")
s3,p3,v3,w3,h3,b3,u3 = upload(png(False), "avatar.png", "uniq_%d" % int(time.time()))
print(f"  纯黑图 HTTP {s3} public_id={p3} version={v3} {w3}x{h3} bytes={b3}")
print(f"    url={u3}")

print()
print("=== 场景 3：不传 public_id（当前代码的行为：靠 filename 决定）===")
s4,p4,v4,w4,h4,b4,u4 = upload(png(True), "avatar.png")
print(f"  彩色图 HTTP {s4} public_id={p4} version={v4} {w4}x{h4} bytes={b4}")
print(f"    url={u4}")
