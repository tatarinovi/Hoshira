#pragma once

#include "skeleton.h"

namespace mist {
struct Setup : Anchors {
    struct Blink { double center, close, hold, open; };
    std::vector<Blink> blinks;
    double lift, shift, arms, roll, yaw, nod, strands, swing, lag, skirtLag, hem;

    Setup(const Anchors &joints, const QJsonObject &idle) : Anchors(joints) {
        value(idle,"version",1,1);
        value(idle,"seconds",Rig::seconds,Rig::seconds);
        auto angle = [&](QString key) { return value(idle,key,0,5)*std::numbers::pi/180; };
        lift=value(idle,"breathLift",0,10);
        shift=value(idle,"weightShift",0,24);
        arms=value(idle,"armSwing",0,5);
        roll=angle("headRollDegrees");
        yaw=angle("yawDegrees");
        nod=angle("nodDegrees");
        strands=value(idle,"strandSwing",0,3);
        swing=angle("braidSwingDegrees");
        lag=value(idle,"braidLagSeconds",0,1.2);
        skirtLag=value(idle,"skirtLagSeconds",0,.6);
        hem=value(idle,"hemLift",0,3);
        if (!idle["blinks"].isArray()) throw std::runtime_error("Не задано расписание морганий");
        for (auto v:idle["blinks"].toArray()) {
            auto b=v.toObject();
            blinks.push_back({value(b,"center",0,Rig::seconds),value(b,"close",.02,.4),
                              value(b,"hold",0,.3),value(b,"open",.02,.5)});
        }
    }
};

// Вычисляем все задержки из одной замкнутой шкалы, без интегратора и прогрева.
// У фазы и всех производных совпадают значения по обе стороны от конца цикла.
struct Pose {
    static constexpr double omega=2*std::numbers::pi/Rig::seconds;
    const Setup &s;
    Controls k;
    double t, breath, weight, eyelid=0, roll, yaw, pitch;
    Point pelvis, rise, headOffset;
    double dress=0;

    static double support(double a) {
        // На опорной ноге чуть задерживаемся, слева и справа на разное время.
        return .90*std::sin(a-.46)+.115*std::sin(3*a-1.42)+.085*std::sin(2*a+.28);
    }
    static double tilt(double a) {
        return .72*std::sin(a-.22)+.23*std::sin(2*a+.85)+.12*std::sin(3*a-.16);
    }

    Pose(const Setup &setup, double seconds, Controls controls)
        :s(setup),k(controls),t(omega*std::remainder(seconds,double(Rig::seconds))) {
        double cycle=2*t+.25*std::sin(t-.67);
        breath=k.breath*(.89*std::sin(cycle)+.13*std::sin(2*cycle+.24));
        weight=k.weight*support(t);
        for (auto b:s.blinks) {
            double dt=std::remainder(seconds-b.center,double(Rig::seconds));
            double f=smooth(-b.close-b.hold/2,-b.hold/2,dt)
                    *(1-smooth(b.hold/2,b.open+b.hold/2,dt));
            eyelid=std::max(eyelid,f*k.blink);
        }
        // Таз ведёт перенос, грудная клетка догоняет его с противонаклоном.
        pelvis={s.shift*weight,-1.7*weight*weight-.45*breath};
        rise={s.shift*.78*k.weight*support(t-.086)+.65*breath,pelvis.y-s.lift*breath};
        double lean=k.lean*k.reaction;
        roll=s.roll*k.head*tilt(t)+.055*lean;
        yaw=s.yaw*k.head*(.74*std::sin(t-.60)+.26*std::sin(3*t+.47))+.013*lean;
        pitch=s.nod*k.head*(.75*std::sin(2*t-.44)+.25*std::sin(t+.6))-.028*k.reaction;
        headOffset=rise+Point{k.head*(2.5*std::sin(t-.76)+.87*std::sin(2*t+.72))+2.7*lean,
                              -pitch*37+4.8*k.reaction};
        // При надевании обе руки поднимают плечевой пояс. Голова слегка
        // подаётся вперёд и выпрямляется вслед за посадкой дужки.
        double h=k.headphones;
        dress=smooth(.19,.62,h)*smooth(.985,.74,h);
        double duck=smooth(.41,.61,h)*smooth(.851,.67,h);
        pitch-=.036*duck;
        roll-=.017*duck;
        headOffset.y+=6.8*duck;
        eyelid=1.-(1.-eyelid)*(1.-.44*duck);
        bendBraid();
    }

    Point chest(Point p) const {
        double x=p.x-s.waist.x;
        double spine=smooth(s.waist.y-45,s.neck.y+40,p.y);
        double ribs=smooth(395,510,p.y)*smooth(690,545,p.y);
        double shoulder=smooth(34,148,std::abs(x))*smooth(607,425,p.y);
        Point offset=mix(pelvis,rise,spine);
        offset.x+=x*(.013*ribs*breath-.015*shoulder*k.reaction);
        offset.y+=x*weight*(.020*spine-.011)
            -breath*ribs*(1.9+1.3*std::max(0.,1-x*x/24000.))
            -(5.3*k.reaction+9.*dress)*shoulder;
        return p+offset;
    }

    Point skull(Point p, Part part) const {
        // Общая проекция лица и корней волос. Глубина меняется плавно, чтобы
        // глаза, уши и линия челюсти не смещались по отдельности.
        Point center={s.head.x,s.head.y-80};
        Point v=p-center;
        double depth=std::max(0.,1-v.x*v.x/22201.-v.y*v.y/25600.);
        double z=48*depth;
        double x=v.x*std::cos(yaw)+z*std::sin(yaw);
        z=z*std::cos(yaw)-v.x*std::sin(yaw);
        double y=v.y*std::cos(pitch)-z*std::sin(pitch);
        Point q=rotate(center+Point{x,y},s.head,roll)+headOffset;
        if (part==Part::Portrait) return q;
        using enum Part;
        if (part==HairBack || part==Bow || part==Braid) {
            // За лентой нет нахлёста исходных слоёв. В области узла у задней
            // пряди, банта и начала косы строго одно поле деформации.
            double root=std::lerp(smooth(477,532,p.x)*smooth(271,378,p.y),
                                  1.,smooth(391,417,p.y));
            q=mix(q,chest(p),root);
        }
        double u=0, delay=0, side=1;
        switch (part) {
        case HairBack: u=smooth(234,359,p.y)*smooth(511,449,p.x); delay=.65; break;
        case Fringe: u=smooth(181,324,p.y)*smooth(512,408,p.x); delay=.45; break;
        case Bang: u=smooth(174,280,p.y); delay=.18; break;
        case LockLeft: u=smooth(244,337,p.y); delay=.55; break;
        case LockRight: u=smooth(243,303,p.y); delay=.33; side=-1; break;
        default: return q;
        }
        double w=t-.20*u;
        double wave=.6*std::sin(2*w-delay)+.26*std::sin(3*w-2*delay)+.22*tilt(w);
        double swing=k.hair*s.strands*u;
        q.x+=swing*(wave+side*.65*(k.follow-k.reaction)-.45*k.follow*k.lean);
        q.y+=swing*(side*.18*wave+.34*k.follow);
        return q;
    }

    static constexpr int links=10;
    static constexpr double link=29.;
    std::array<Point,links+1> bends{};
    void bendBraid() {
        // Угол звена запаздывает сильнее к концу косы. Накапливаем смещения
        // без изменения длины оси звеньев, один раз для всех вершин кадра.
        for (int i=0;i<links;++i) {
            double u=(i+.5)/links;
            double w=t-omega*s.lag*u;
            double a=s.swing*k.braid*smooth(.12,.58,u)*
                (.56*std::sin(2*w+.42)+.24*std::sin(3*w-.94)+.41*tilt(w)
                 +.47*k.follow+.52*(k.reaction-k.follow)*k.lean+.32*dress);
            bends[i+1]=bends[i]+Point{-std::sin(a),std::cos(a)-1}*link;
        }
    }
    Point braid(Point p) const {
        if (p.y<=s.ribbon.y+52) return skull(p,Part::Braid);
        double n=std::clamp((p.y-s.ribbon.y)/link,0.,double(links));
        int i=std::min(int(n),links-1);
        Point offset=mix(bends[i],bends[i+1],n-i);
        // Поворот поперечного среза по касательной без ступенек на стыках.
        auto slope=[&](int j) {
            int a=std::max(0,j-1), b=std::min(links,j+1);
            return (bends[b].x-bends[a].x)/(link*(b-a));
        };
        double dx=p.x-s.ribbon.x;
        offset.y-=dx*std::lerp(slope(i),slope(i+1),n-i);
        offset.y-=1.5*breath*std::sin(n*std::numbers::pi/links);
        Point q=p+(chest(s.ribbon)-s.ribbon)+offset;
        return mix(chest(p),q,smooth(s.ribbon.y+52,s.ribbon.y+132,p.y));
    }

    Point arm(Point p, bool right) const {
        Point shoulder=right?s.shoulderR:s.shoulderL;
        Point elbow=right?s.elbowR:s.elbowL;
        Point wrist=right?s.wristR:s.wristL;
        double side=right?1:-1;
        double u=smooth(elbow.y-80,wrist.y,p.y);
        double f=smooth(wrist.y+12,wrist.y+147,p.y);
        double a=t-.11*u-.12*f;
        double wave=.72*std::sin(2*a+.42*side)+.28*std::sin(3*a-.64*side);
        // На уровне подола размах направлен преимущественно наружу. При
        // нейтральной позе между пальцами и крайними складками всего 8 пикселей.
        double swing=side*(.42+.58*wave)-.19*std::cos(a-.45)+.13*f*std::sin(3*a);
        double x=pelvis.x+k.arms*s.arms*swing;
        double y=.81*(chest(shoulder)-shoulder).y+k.arms*(1.24*wave+.44*f*std::sin(3*a));
        Point q=mix(chest(p),p+Point{x,y},smooth(elbow.y-80,wrist.y-25,p.y));
        q.x+=side*k.arms*s.arms*.67*wave*4*u*(1-u);
        return q;
    }
    Point leg(Point p, bool right) const {
        Point knee=right?s.kneeR:s.kneeL;
        Point ankle=right?s.ankleR:s.ankleL;
        double side=right?1:-1;
        // Опорное колено разгибается, свободное чуть больше следует за тазом.
        double load=side*weight;
        Point mid={pelvis.x*(.47-.15*load),-.95*load+.34*pelvis.y};
        Point hip={pelvis.x,pelvis.y-1.2*load};
        Point d=mix(hip,mid,smooth(926,knee.y,p.y));
        return p+d*smooth(ankle.y-26,knee.y,p.y);
    }
    Point skirt(Point p) const {
        double u=smooth(s.waist.y+40,1022,p.y);
        double x=(p.x-s.waist.x)/201.;
        double w=t-omega*s.skirtLag*u;
        double lag=1.65*std::tanh(s.shift*(support(w)-support(t))/2.3);
        double wave=std::sin(3*w-2.7*x+.37*std::sin(t));
        double flutter=.73*std::sin(2*w-.54+1.8*x)+.27*wave;
        Point offset={lag+.36*x*wave,s.hem*flutter};
        return chest(p)+offset*(u*k.skirt);
    }
    Point vertex(Part part, Point p) const {
        using enum Part;
        switch (part) {
        case Neck: return mix(skull(p,Portrait),chest(p),smooth(294,s.neck.y-15,p.y));
        case Torso: return chest(p);
        case ArmLeft: case HandLeft: return arm(p,false);
        case ArmRight: case HandRight: return arm(p,true);
        case LegLeft: return leg(p,false);
        case LegRight: return leg(p,true);
        case SandalLeft: case SandalRight: return p;
        case Skirt: return skirt(p);
        case Braid: return braid(p);
        default: return skull(p,part);
        }
    }
};
}
