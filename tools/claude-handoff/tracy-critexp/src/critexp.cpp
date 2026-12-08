// Exports a .tracy capture as text lines for critical-path analysis.
// T tid pid samples name
// F frameset idx start end            (frame marks; end=-1 if unknown)
// Z tid depth start end name          (all CPU zones, nested)
// C tid start end wakeup cpu wcpu reason state   (thread running intervals)
// P cpu start end tid                 (per-CPU timeline)
// S tid time addr...                  (samples, up to 24 frames)
// M tid time text                     (messages)
#include <chrono>
#include <cstdio>
#include <cstring>
#include <memory>
#include <thread>
#include <functional>
#include "../../server/TracyFileRead.hpp"
#include "../../server/TracyWorker.hpp"
using namespace tracy;
static void clean(char* b){ for(char* p=b;*p;p++) if(*p=='\n'||*p=='\r') *p=' '; }
int main(int argc, char** argv){
  if(argc<3){ fprintf(stderr,"usage: %s in.tracy out.txt [nosamples]\n",argv[0]); return 1; }
  bool samples = argc<4;
  std::unique_ptr<FileRead> f(FileRead::Open(argv[1]));
  if(!f){ fprintf(stderr,"cannot open\n"); return 1; }
  Worker w(*f, EventType::All, true);
  while(!w.IsBackgroundDone()) std::this_thread::sleep_for(std::chrono::milliseconds(50));
  FILE* o=fopen(argv[2],"w");
  fprintf(o,"I res=%lld first=%lld last=%lld pid=%llu cpus=%d\n",(long long)w.GetResolution(),(long long)w.GetFirstTime(),(long long)w.GetLastTime(),(unsigned long long)w.GetPid(),w.GetCpuDataCpuCount());
  for(auto t: w.GetThreadData()){
    const char* nm=w.GetThreadName(t->id);
    fprintf(o,"T %llu %llu %zu %s\n",(unsigned long long)t->id,(unsigned long long)w.GetPidFromTid(t->id),(size_t)t->samples.size(),nm?nm:"?");
  }
  for(auto fd: w.GetFrames()){
    const char* nm = fd->name==0 ? "main" : w.GetString(fd->name);
    size_t n=w.GetFrameCount(*fd);
    for(size_t i=0;i<n;i++) fprintf(o,"F %s %zu %lld %lld\n",nm,i,(long long)w.GetFrameBegin(*fd,i),(long long)w.GetFrameEnd(*fd,i));
  }
  for(auto t: w.GetThreadData()){
    std::function<void(const ZoneEvent&,int)> emit=[&](const ZoneEvent& z,int d){
      const char* n=w.GetZoneName(z);
      long long e = z.IsEndValid()? z.End() : -1;
      fprintf(o,"Z %llu %d %lld %lld %s\n",(unsigned long long)t->id,d,(long long)z.Start(),e,n?n:"?");
      if(z.HasChildren()){
        auto& ch=w.GetZoneChildren(z.Child());
        if(ch.is_magic()){ auto& vec=*(Vector<ZoneEvent>*)&ch; for(auto& c: vec) emit(c,d+1); }
        else for(auto& c: ch) emit(*c,d+1);
      }
    };
    if(t->timeline.empty()) continue;
    if(t->timeline.is_magic()){ auto& vec=*(Vector<ZoneEvent>*)&t->timeline; for(auto& z: vec) emit(z,0); }
    else { for(auto& zp: t->timeline) emit(*zp,0); }
  }
  for(auto t: w.GetThreadData()){
    auto cs=w.GetContextSwitchData(t->id);
    if(!cs) continue;
    for(auto& c: cs->v) fprintf(o,"C %llu %lld %lld %lld %d %d %d %d\n",(unsigned long long)t->id,(long long)c.Start(),(long long)(c.IsEndValid()?c.End():-1),(long long)c.WakeupVal(),c.Cpu(),c.WakeupCpu(),(int)c.Reason(),(int)c.State());
  }
  auto cpu=w.GetCpuData(); int nc=w.GetCpuDataCpuCount();
  for(int i=0;i<nc;i++) for(auto& c: cpu[i].cs)
    fprintf(o,"P %d %lld %lld %llu\n",i,(long long)c.Start(),(long long)(c.IsEndValid()?c.End():-1),(unsigned long long)w.DecompressThreadExternal(c.Thread()));
  for(auto& m: w.GetMessages()){
    char buf[512]; snprintf(buf,sizeof buf,"%s",w.GetString(m->ref)); clean(buf);
    fprintf(o,"M %llu %lld %s\n",(unsigned long long)w.DecompressThread(m->thread),(long long)m->time,buf);
  }
  for(auto g: w.GetGpuData()){
    const char* gn = g->name.Active()? w.GetString(g->name) : "gpu";
    for(auto& td: g->threadData){
      std::function<void(const GpuEvent&,int)> emitg=[&](const GpuEvent& z,int d){
        const char* n=w.GetZoneName(z);
        fprintf(o,"G %s|%d %lld %lld %s\n",gn,d,(long long)z.GpuStart(),(long long)z.GpuEnd(),n?n:"?");
        if(z.Child()>=0){ auto& ch=w.GetGpuChildren(z.Child());
          if(ch.is_magic()){ auto& v=*(Vector<GpuEvent>*)&ch; for(auto& c: v) emitg(c,d+1); } else for(auto& c: ch) emitg(*c,d+1); }
      };
      auto& tl=td.second.timeline; if(tl.empty()) continue;
      if(tl.is_magic()){ auto& v=*(Vector<GpuEvent>*)&tl; for(auto& c: v) emitg(c,0); } else for(auto& zp: tl) emitg(*zp,0);
    }
  }
  for(auto pd: w.GetPlots()){
    const char* nm=w.GetString(pd->name);
    for(auto& it: pd->data) fprintf(o,"V %lld %g %s\n",(long long)it.time.Val(),it.val,nm);
  }
  for(auto& kv: const_cast<Worker&>(w).GetCallstackFrameMap()){
    auto d=kv.second; if(!d||d->size==0) continue;
    char a[512],b[512];
    snprintf(a,sizeof a,"%s",w.GetString(d->data[d->size-1].name)); clean(a);
    snprintf(b,sizeof b,"%s",w.GetString(d->data[0].name)); clean(b);
    fprintf(o,"Y %llx\t%s\t%s\t%s\n",(unsigned long long)w.GetCanonicalPointer(kv.first),d->imageName.Active()?w.GetString(d->imageName):"?",a,b);
  }
  if(samples) for(auto t: w.GetThreadData()){
    for(auto& s: t->samples){
      auto& cs=w.GetCallstack(s.callstack.Val());
      fprintf(o,"S %llu %lld",(unsigned long long)t->id,(long long)s.time.Val());
      int n=0; for(auto& fr: cs){ fprintf(o," %llx",(unsigned long long)w.GetCanonicalPointer(fr)); if(++n>=24) break;}
      fprintf(o,"\n");
    }
  }
  fclose(o); return 0;
}
