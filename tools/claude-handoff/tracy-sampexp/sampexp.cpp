#include <algorithm>
#include <chrono>
#include <cstdio>
#include <memory>
#include <thread>
#include <vector>
#include <map>
#include <string>
#include <cstring>
#include "../../server/TracyFileRead.hpp"
#include "../../server/TracyWorker.hpp"
using namespace tracy;
int main(int argc, char** argv){
  std::unique_ptr<FileRead> f(FileRead::Open(argv[1]));
  Worker w(*f, EventType::All, true);
  while(!w.IsBackgroundDone()) std::this_thread::sleep_for(std::chrono::milliseconds(50));
  FILE* o=fopen(argv[2],"w");
  for(auto t: w.GetThreadData()){
    const char* nm=w.GetThreadName(t->id);
    fprintf(o,"T %llu %zu %s\n",(unsigned long long)t->id,(size_t)t->samples.size(),nm?nm:"?");
  }
  for(auto t: w.GetThreadData()){
    for(auto& s: t->samples){
      auto& cs=w.GetCallstack(s.callstack.Val());
      fprintf(o,"S %llu %lld",(unsigned long long)t->id,(long long)s.time.Val());
      int n=0; for(auto& fr: cs){ fprintf(o," %llx",(unsigned long long)w.GetCanonicalPointer(fr)); if(++n>=24) break;}
      fprintf(o,"\n");
    }
  }
  for(auto t: w.GetThreadData()){
    auto emit=[&](const ZoneEvent& z){
      const char* n=w.GetZoneName(z);
      if(n && strstr(n,"title records phase")) fprintf(o,"Z %llu %lld %lld %s\n",(unsigned long long)t->id,(long long)z.Start(),(long long)z.End(),n);
    };
    if(t->timeline.empty()) continue;
    if(t->timeline.is_magic()){ auto& vec=*(Vector<ZoneEvent>*)&t->timeline; for(auto& z: vec) emit(z); }
    else { for(auto& zp: t->timeline) emit(*zp); }
  }
  fclose(o); return 0;
}
