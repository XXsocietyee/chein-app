import json,sys
T=["SettingsSourceLegalCatalog","SettingsLegalContracts","SessionExpiryNotice","PlayExperienceContracts","EnvironmentExpiryClock","AccountComplianceContracts","RoamContracts","OrderLifecycleContracts","IMUnreadTotal","HomeCityLocationConsent","LocationShareContracts","PersonalLocationSharePolicy","PersonalLocationShareDistanceBand","MediaUploadRetry","OfflineIdempotentWriteQueue","RegionalConfiguration","AppPreferences","APIConfiguration","PlayKitScreenContracts","CheinData"]
def load(p):
    d=json.load(open(p)); out={}; tot=[0,0]
    for f in d["data"][0]["files"]:
        name=f["filename"].rsplit("/",1)[-1][:-6]
        s=f["summary"]["lines"]
        if "/Sources/QuestifyCore/" in f["filename"] or "/Sources/CheinRoute/" in f["filename"]:
            tot[0]+=s["covered"]; tot[1]+=s["count"]
        if name in T: out[name]=(s["covered"],s["count"])
    return out,tot
b,bt=load(sys.argv[1]); a,at=load(sys.argv[2]) if len(sys.argv)>2 else (b,bt)
print(f"{'file':38} {'before':>16} {'after':>16}")
sb=[0,0]; sa=[0,0]
for t in T:
    x=b.get(t,(0,0)); y=a.get(t,(0,0)); sb[0]+=x[0]; sb[1]+=x[1]; sa[0]+=y[0]; sa[1]+=y[1]
    pct=lambda v: f"{v[0]:5}/{v[1]:5} {100*v[0]/v[1] if v[1] else 0:5.1f}%"
    print(f"{t:38} {pct(x):>16} {pct(y):>16}")
pct=lambda v: f"{v[0]}/{v[1]} {100*v[0]/v[1] if v[1] else 0:.1f}%"
print("targeted total", pct(sb), "->", pct(sa)); print("all Linux-built Core+CheinData", pct(bt), "->", pct(at))
