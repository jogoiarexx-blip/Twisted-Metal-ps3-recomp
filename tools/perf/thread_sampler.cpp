// thread_sampler: external sampler. Usage: thread_sampler <pid> <seconds> [topN]
// For each thread, suspends it every ~2ms, captures RIP + a short stack walk (RtlVirtualUnwind via StackWalk64
// is avoided; we use RtlCaptureContext-less manual unwind with RtlLookupFunctionEntry) and prints the hottest
// (module!symbol) leaf and first non-ntdll caller per thread.
#include <windows.h>
#include <tlhelp32.h>
#include <dbghelp.h>
#include <cstdio>
#include <map>
#include <string>
#include <vector>
#include <algorithm>
#pragma comment(lib,"dbghelp.lib")
static std::string sym(HANDLE h, DWORD64 a){
  char buf[sizeof(SYMBOL_INFO)+256]; SYMBOL_INFO* s=(SYMBOL_INFO*)buf; s->SizeOfStruct=sizeof(SYMBOL_INFO); s->MaxNameLen=255;
  DWORD64 d=0; IMAGEHLP_MODULE64 m{}; m.SizeOfStruct=sizeof(m);
  char out[400];
  if(SymGetModuleInfo64(h,a,&m)){
    if(SymFromAddr(h,a,&d,s)) snprintf(out,sizeof out,"%s!%s+0x%llx",m.ModuleName,s->Name,(unsigned long long)d);
    else snprintf(out,sizeof out,"%s+0x%llx",m.ModuleName,(unsigned long long)(a-m.BaseOfImage));
  } else snprintf(out,sizeof out,"0x%llx",(unsigned long long)a);
  return out;
}
int main(int argc,char**argv){
  DWORD pid=atoi(argv[1]); int secs=atoi(argv[2]); int top=argc>3?atoi(argv[3]):4;
  HANDLE hp=OpenProcess(PROCESS_ALL_ACCESS,FALSE,pid); if(!hp){puts("open fail");return 1;}
  SymSetOptions(SYMOPT_DEFERRED_LOADS|SYMOPT_UNDNAME); SymInitialize(hp,NULL,TRUE);
  std::map<DWORD,std::map<std::string,int>> leaf,caller; std::map<DWORD,int> tot;
  DWORD t0=GetTickCount();
  while(GetTickCount()-t0<(DWORD)secs*1000){
    HANDLE sn=CreateToolhelp32Snapshot(TH32CS_SNAPTHREAD,0); THREADENTRY32 te{sizeof te};
    std::vector<DWORD> ids; if(Thread32First(sn,&te)) do{ if(te.th32OwnerProcessID==pid) ids.push_back(te.th32ThreadID);}while(Thread32Next(sn,&te)); CloseHandle(sn);
    for(DWORD id:ids){
      HANDLE ht=OpenThread(THREAD_ALL_ACCESS,FALSE,id); if(!ht)continue;
      if(SuspendThread(ht)!=(DWORD)-1){
        CONTEXT c{}; c.ContextFlags=CONTEXT_FULL;
        if(GetThreadContext(ht,&c)){
          DWORD64 rip=c.Rip, rsp=c.Rsp; std::string l=sym(hp,rip); std::string cl="?";
          for(int i=0;i<24;i++){ // unwind
            DWORD64 base; PRUNTIME_FUNCTION rf=(PRUNTIME_FUNCTION)RtlLookupFunctionEntry(rip,&base,NULL);
            if(!rf){ // leaf w/o unwind: assume return addr at rsp
              ReadProcessMemory(hp,(void*)rsp,&rip,8,NULL); rsp+=8; }
            else { PVOID hd; DWORD64 ef; CONTEXT cc=c; cc.Rip=rip; cc.Rsp=rsp; /* unwind in remote process not possible: use local table only for ntdll/kernel */
              break; }
            std::string s=sym(hp,rip); if(s.find("ntdll")==std::string::npos&&s.find("KERNEL")==std::string::npos){cl=s;break;}
          }
          // simple fallback: scan stack for first return address into twistedmetal image
          if(cl=="?"){ DWORD64 st[256]; SIZE_T n=0; ReadProcessMemory(hp,(void*)c.Rsp,st,sizeof st,&n);
            for(size_t i=0;i<n/8;i++){ IMAGEHLP_MODULE64 m{}; m.SizeOfStruct=sizeof m; if(SymGetModuleInfo64(hp,st[i],&m)&&strstr(m.ModuleName,"twisted")){ cl=sym(hp,st[i]); break; } } }
          leaf[id][l]++; caller[id][cl]++; tot[id]++;
        }
        ResumeThread(ht);
      }
      CloseHandle(ht);
    }
    Sleep(2);
  }
  std::vector<std::pair<int,DWORD>> o; for(auto&k:tot)o.push_back({k.second,k.first});
  for(auto&p:o){ (void)p; }
  for(auto&k:tot){
    // report only threads that are not purely parked: show all, caller will filter
    printf("tid %lu samples %d\n",k.first,k.second);
    std::vector<std::pair<int,std::string>> v; for(auto&x:leaf[k.first])v.push_back({x.second,x.first}); std::sort(v.rbegin(),v.rend());
    for(int i=0;i<top&&i<(int)v.size();i++)printf("   leaf %4d %s\n",v[i].first,v[i].second.c_str());
    v.clear(); for(auto&x:caller[k.first])v.push_back({x.second,x.first}); std::sort(v.rbegin(),v.rend());
    for(int i=0;i<top&&i<(int)v.size();i++)printf("   from %4d %s\n",v[i].first,v[i].second.c_str());
  }
}
