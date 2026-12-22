"""Compile Core on Linux for unit tests: copy every Core/*.swift into Sources/QuestifyCore (with Linux-only
patches for Darwin-only API), build, and drop files that do not compile until the target builds.
Nothing here changes Core. Dropped files are written to dropped.txt. Run via run.sh."""
import subprocess,re,os,sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
H=os.path.dirname(os.path.abspath(__file__)); REPO=os.path.abspath(os.path.join(H,"..","..")); src=H+"/Sources/QuestifyCore"
os.makedirs(src,exist_ok=True)
allf=sorted(os.path.relpath(os.path.join(d,f),REPO+"/Core") for d,_,fs in os.walk(REPO+"/Core") for f in fs if f.endswith(".swift"))
flat=lambda f: f.replace("/","__")
# Start from the known Linux-incompatible set; pass FRESH=1 to rediscover it.
seed=H+"/dropped.txt" if os.path.exists(H+"/dropped.txt") else H+"/known-dropped.txt"
drop=set() if os.environ.get("FRESH") else set(l.strip() for l in open(seed) if l.strip())
UNAV={"AppIntents","ActivityKit","SwiftUI","StoreKit","MetricKit","UIKit","CoreLocation","Security","AuthenticationServices","UserNotifications","WidgetKit","AVFoundation","CoreMotion","Photos","MapKit","WebKit"}
def unguarded(path):
    depth=0
    for line in open(path,encoding="utf-8"):
        t=line.strip()
        if t.startswith("#if"): depth+=1
        elif t.startswith("#endif"): depth-=1
        elif depth==0:
            m=re.match(r"(?:@\w+\s+)*import\s+(?:struct |class |enum |func )?(\w+)",t)
            if m and m.group(1) in UNAV: return True
    return False
for f in allf:
    if unguarded(REPO+"/Core/"+f): drop.add(f)
for it in range(int(os.environ.get("ITERS","40"))):
    for f in os.listdir(src): os.remove(os.path.join(src,f))
    keep=[f for f in allf if f not in drop]
    PATCH={"PublishModesContracts.swift":[('            case .collaborators: return .init(id: id, name: o["nickname"]?.text ?? "", detail: o["followNum"]?.text ?? o["followNum"]?.integer.map(String.init) ?? "—")', '            case .collaborators: let n: String = o["nickname"]?.text ?? ""; let f: String? = o["followNum"]?.integer.map { String($0) }; let t: String? = o["followNum"]?.text; let d: String = t ?? f ?? "—"; return .init(id: id, name: n, detail: d)'),('            default: return .init(id: id, name: o["categoryName"]?.text ?? o["name"]?.text ?? o["title"]?.text ?? "")', '            default: let a: String? = o["categoryName"]?.text; let b: String? = o["name"]?.text; let c: String = o["title"]?.text ?? ""; return .init(id: id, name: a ?? b ?? c)'),("        return raw.compactMap { row in\n            guard let o = row.object, let id = o[\"id\"]?.integer","        return raw.compactMap { (row: ProjectEditJSON) -> PublishingOption? in\n            guard let o = row.object, let id = o[\"id\"]?.integer")],"OfflineIdempotentWriteQueue.swift":[("URLError(URLError.Code(rawValue: nsError.code))","URLError(URLError.Code(rawValue: nsError.code)!)")]}
    def text(f):
        t=open(REPO+"/Core/"+f).read()
        if f=="LocaleDisplay.swift":
            import ldpatch; t=ldpatch.patch(t)
        for a,b in PATCH.get(f,[]): t=t.replace(a,b)
        return t
    def text2(f):
        t=text(f)
        t=re.sub(r"^import Darwin$","import Glibc",t,flags=re.M).replace("Darwin.","Glibc.")
        if "S_IFMT" in t or "st_mtimespec" in t:
            t=re.sub(r"mode_t\((S_IF\w+)\)",r"mode_t(Glibc.\1)",t)
            t=t.replace("st_mtimespec","st_mtim").replace("info.st_size","Int64(info.st_size)").replace("after.st_size","Int64(after.st_size)")
        return t
    for f in keep: open(os.path.join(src,flat(f)),"w").write(text2(f)+"\n#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\nimport LinuxShims\n")
    r=subprocess.run(["swift","build","--target","QuestifyCore","-j","4"],cwd=H,capture_output=True,text=True)
    out=r.stdout+r.stderr; open(H+f"/.build-{it}.log","w").write(out)
    bad=set(x.replace("__","/") for x in re.findall(r"/Sources/QuestifyCore/([^/:]+\.swift):\d+:\d+: error:",out))
    print("iter",it,"keep",len(keep),"bad",len(bad),"rc",r.returncode,flush=True)
    open(H+"/dropped.txt","w").write("\n".join(sorted(drop|bad))+"\n")
    if r.returncode==0: print("BUILD OK"); break
    if not bad: print(out[-3000:]); break
    drop|=bad
