// Карты цилиндрических сечений. В каждой строке первые пять отсчётов
// описывают геометрию в 1/128 пикселя, остальное — развёртка материала.
#include "mesh.h"
#include <QDir>
#include <iostream>
#include <numbers>
#include <numeric>

using namespace naomi;
namespace {
constexpr int slices=8, pitch=256, width=240;
using Section=std::array<double,5>;
struct Strip {
    QString name;
    int offset, y0, height;
};
using Range=std::pair<int,int>;

Range coverage(const QImage &im,int y){
    int lo=420,hi=-1;
    for(int row=std::max(0,y-5);row<=std::min(1043,y+5);row++)
        for(int x=0;x<420;x++)
            if(qAlpha(im.pixel(x,row))>0) {
                lo=std::min(lo,x);
                hi=std::max(hi,x);
            }
    return {lo,hi};
}

Section section(const QString &name,int k,int y,double left,double right){
    Section s{left,std::lerp(left,right,.25),std::midpoint(left,right),std::lerp(left,right,.75),right};
    double influence=0.;
    Section target=s;
    if(name=="head"){
        // Меридианы глаз и переносицы сходятся у дальнего виска в профиль.
        constexpr int eyes[8][3]={{186,210,234},{225,249,263},{256,275,279},{246,259,271},
                                  {186,210,234},{149,161,174},{141,145,164},{157,171,195}};
        for(int j=1;j<=3;j++)target[j]=eyes[k][j-1];
        influence=smooth(63,118,y)*smooth(208,174,y);
    } else if(!name.startsWith("arm") && name!="worn" && name!="neck"){
        // Грудь разворачивается по более длинной дуге, чем таз.
        double mid=std::sin(k*std::numbers::pi/4.);
        double center=s[2]+mid*(right-left)*(.27+.062*smooth(190,295,y)*smooth(390,310,y));
        target[2]=center;
        target[1]=std::midpoint(center,left);
        target[3]=std::midpoint(center,right);
        influence=smooth(187,235,y)*smooth(607,448,y);
    }
    for(int j=1;j<4;j++){
        auto anchor=std::clamp(target[j],s[j-1]+1.,right-4+j);
        s[j]=std::clamp(std::lerp(s[j],anchor,influence),s[j-1]+1.,right-4+j);
    }
    return s;
}
void project(const QDir &root, QImage &atlas,const Strip &strip, int k){
    auto path=root.filePath(strip.name+"_"+QString::number(k)+".png");
    QImage im=QImage(path).convertToFormat(format);
    if(im.size()!=QSize(420,1044)) throw std::runtime_error(path.toStdString());
    std::vector<Range> spans;
    for(int y=0;y<strip.height;y++) spans.push_back(coverage(im,y+strip.y0));
    for(int j=0;j<strip.height;j++){
        int y=strip.y0+j;
        auto [lo,hi]=spans[j];
        if(hi<lo){
            // Continue terminal cross-sections through the transparent gutter.
            for(int d=1;d<strip.height;d++){
                auto a=spans[std::clamp(j-d,0,strip.height-1)];
                auto b=spans[std::clamp(j+d,0,strip.height-1)];
                if(a.first<=a.second){lo=a.first;hi=a.second;break;}
                if(b.first<=b.second){lo=b.first;hi=b.second;break;}
            }
            if(hi<lo){lo=185;hi=235;}
        }
        double left=std::max(1,lo-5),right=std::min(418,hi+6);
        auto knots=section(strip.name,k,y,left,right);
        auto row=reinterpret_cast<QRgb *>(atlas.scanLine(j+strip.offset))+pitch*k;
        for(int i=0;i<5;i++){
            int x=qRound(knots[i]*128);
            row[i]=qRgb(x>>8,x&255,0);
        }
        if(y<0 || y>=1043) continue;
        for(int i=0;i<width;i++){
            double u=(i+.5)*4./width;
            int a=int(u);
            double x=std::lerp(knots[a],knots[a+1],u-a);
            row[10+i]=sample(im,x-.5,y);
        }
    }
}
void build(const QDir &root,const QDir &out,QString name,int h,const std::vector<Strip> &layers) {
    QImage atlas=clearImage({slices*pitch,h});
    for(auto &layer:layers)
        for(int k=0;k<slices;k++)project(root,atlas,layer,k);
    if(!atlas.save(out.filePath("turn-"+name+".png")))throw std::runtime_error("Ошибка экспорта UV");
}
}
int main(int argc,char **argv){
    if(argc!=3||!QDir().mkpath(argv[2]))return 2;
    QDir root(argv[1]),out(argv[2]);
    try {
        for(QString id:{"top","tank","iris","base"})
            build(root,out,id,1760,{{id,0,156,896},{"armL_"+id,896,192,432},{"armR_"+id,1328,192,432}});
        build(root,out,"portrait",640,{{"head",0,0,228},{"worn",232,0,228},{"neck",464,152,176}});
    } catch(const std::exception &e){
        std::cerr<<e.what()<<'\n';
        return 1;
    }
    return 0;
}
