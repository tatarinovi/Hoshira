#pragma once

#include "mesh.h"
#include "rig.h"
#include <QJsonArray>
#include <QJsonObject>
#include <numbers>

namespace mist {
enum class Part {
    HairBack, Neck, SkirtRear, FarLeg, NearLeg, Support, UpperArm, Torso, Skirt,
    Forearm, Portrait, Fringe, LockLeft, LockRight, Bang, Braid, Bow
};
inline const QStringList names{
    "HairBack","Neck","SkirtRear","FarLeg","NearLeg","Support","UpperArm","Torso",
    "Skirt","Forearm","Portrait","Fringe","LockLeft","LockRight","Bang","Braid","Bow"
};

inline double value(const QJsonObject &o, QString key, double lo, double hi) {
    double f = o[key].toDouble(lo-1);
    if (f<lo || f>hi) throw std::runtime_error(("Неверное значение " + key).toStdString());
    return f;
}

struct Setup {
    struct Blink { double center, close, hold, open; };
    Point waist, neck, head, ribbon, knee, ankle;
    double lift, roll, yaw, nod, swing, lag, leg, foot;
    std::vector<Blink> blinks;

    explicit Setup(const QJsonObject &o) {
        auto joint = [&](QString key) {
            auto a = o["anchors"].toObject()[key].toArray();
            if (a.size()!=2 || !a[0].isDouble() || !a[1].isDouble())
                throw std::runtime_error("Не задан сустав");
            return Point{a.at(0).toDouble(), a.at(1).toDouble()};
        };
        auto angle = [&](QString key) { return value(o,key,0,6)*std::numbers::pi/180; };
        waist=joint("waist"); neck=joint("neck"); head=joint("head");
        ribbon=joint("ribbon"); knee=joint("knee"); ankle=joint("ankle");
        lift=value(o,"breathLift",0,15);
        roll=angle("headRollDegrees"); yaw=angle("yawDegrees"); nod=angle("nodDegrees");
        swing=angle("braidSwingDegrees"); lag=value(o,"braidLagSeconds",0,1);
        leg=angle("legSwingDegrees"); foot=angle("ankleDegrees");
        for (auto v: o["blinks"].toArray()) {
            auto b=v.toObject();
            blinks.push_back({value(b,"center",0,8), value(b,"close",.02,.4),
                              value(b,"hold",0,.3), value(b,"open",.02,.5)});
        }
    }
};

inline double phase(double seconds) {
    return 2*std::numbers::pi*(seconds/Rig::seconds-std::floor(seconds/Rig::seconds));
}

// Замкнутые функции времени. Задержка вычисляется в фазе, без истории кадров.
struct Pose {
    const Setup &s;
    Controls k;
    double t, breath, eyelid=0, roll, yaw, pitch, sway, leg, ankle;
    Point rise;
    static double tilt(double a) {
        return .72*std::sin(a-.38)+.28*std::sin(2*a+.75);
    }
    Pose(const Setup &setup, double seconds, Controls controls)
        :s(setup),k(controls),t(phase(seconds)) {
        double cycle=2*t+.18*std::sin(t-.6);
        breath=k.breath*(.88*std::sin(cycle)+.12*std::sin(2*cycle+.5));
        for (auto b:s.blinks) {
            double dt=std::remainder(seconds-b.center,double(Rig::seconds));
            double f=smooth(-b.close-b.hold/2,-b.hold/2,dt)
                    *(1-smooth(b.hold/2,b.open+b.hold/2,dt));
            eyelid=std::max(eyelid,f*k.blink);
        }
        roll=s.roll*k.head*tilt(t);
        yaw=s.yaw*k.head*(.76*std::sin(t-.25)+.24*std::sin(3*t+.4));
        pitch=s.nod*k.head*(.85*std::sin(2*t-.45)+.15*std::sin(t)-.20*eyelid);
        sway=k.head*(3.25*std::sin(t-.22)+1.2*std::sin(2*t+.5));
        rise={sway*.46+.72*breath,-.82*s.lift*breath};
        double wave=3*t+.24*std::sin(t+.6);
        leg=k.leg*s.leg*std::sin(wave-.12)*(.86+.14*std::cos(t));
        ankle=k.leg*s.foot*std::sin(wave-.77);
    }

    Point chest(Point p) const {
        double spine = smooth(s.waist.y+3,s.neck.y+15,p.y);
        double ribs = smooth(384,510,p.y)*smooth(744,540,p.y);
        double dx=p.x-s.waist.x;
        double depth=std::max(0.,1-dx*dx/26000.);
        return p + rise*spine + Point{dx*.014*breath*ribs,
            -breath*(ribs*(1.9+depth*1.6)+spine*dx*.004)};
    }
    Point skull(Point p, Part part) const {
        // Ортографическая проекция объёма головы. Радиус поперечного среза
        // меняется по высоте. У лица, чёлки и задних прядей разная глубина.
        Point center={s.head.x,s.head.y-85};
        Point v=p-center;
        double oval=std::max(0.,1-v.x*v.x/22201.-v.y*v.y/25600.);
        double z=54*oval;
        if (part==Part::HairBack) z=-20*oval;
        if (part==Part::Fringe || part==Part::Bang) z+=10*oval;
        double x=v.x*std::cos(yaw)+z*std::sin(yaw);
        z=z*std::cos(yaw)-v.x*std::sin(yaw);
        double y=v.y*std::cos(pitch)-z*std::sin(pitch);
        Point q=rotate(center+Point{x,y},s.head,roll)+rise+Point{sway,-pitch*43};
        if (part==Part::HairBack)
            q=mix(q,chest(p),smooth(310,s.ribbon.y-12,p.y));
        if (part==Part::LockLeft || part==Part::LockRight || part==Part::Bang) {
            double u=smooth(part==Part::Bang?171:229,part==Part::Bang?278:325,p.y);
            q.x+=k.hair*u*(1.27*std::sin(2*t-.75*u)+.48*std::sin(3*t-1.6*u));
        }
        return q;
    }
    Point braid(Point p) const {
        // Точка крепления следует за плечом. Сегменты ниже банта образуют
        // цепь, углы последовательно запаздывают и накапливаются вдоль длины.
        Point root=s.ribbon;
        double end=std::clamp(p.y-root.y,0.,315.);
        double u=end/315.;
        Point straight=chest(root)+(p-root);
        Point q=straight;
        constexpr int count=8;
        double a=0;
        for (int j=0;j<count;++j) {
            double f=(j+.5)/count;
            double offset=s.lag*f*2*std::numbers::pi/Rig::seconds;
            double w=t-offset;
            a=k.hair*s.swing*smooth(.0,.63,f)*(.70*std::sin(2*w+.42)
                +.24*std::sin(3*w-1.05)+.26*tilt(w));
            double length=std::clamp(end-j*315./count,0.,315./count);
            if (length==0) break;
            q.x-=std::sin(a)*length;
            q.y+=(std::cos(a)-1)*length;
        }
        q.y+=(p.x-root.x)*std::sin(a)*smooth(0,.35,u);
        q.y-=breath*1.9*std::sin(u*std::numbers::pi);
        return mix(chest(p),q,smooth(root.y+24,root.y+116,p.y));
    }
    Point vertex(Part part, Point p) const {
        using enum Part;
        switch (part) {
        case Neck: return mix(skull(p,Portrait),chest(p),smooth(316,s.neck.y,p.y));
        case Support: return mix(chest(p),p,smooth(545,936,p.y));
        case Torso: case UpperArm: case Forearm: case Skirt: return chest(p);
        case NearLeg: {
            Point hinged=rotate(p,s.ankle,ankle*smooth(1420,s.ankle.y+20,p.y));
            // Небольшой вынос голени к зрителю с укорочением проекции.
            double forward=k.leg*.072*std::sin(3*t-.48);
            hinged.y-=(p.y-s.knee.y)*(.24*forward+.5*forward*forward);
            Point q=rotate(hinged,s.knee,leg);
            return mix(p,q,smooth(s.knee.y+54,s.knee.y+178,p.y));
        }
        case FarLeg: case SkirtRear: return p;
        case Braid: case Bow: return braid(p);
        default: return skull(p,part);
        }
    }
};
}
