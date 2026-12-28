#pragma once

#include "headphones.h"

namespace mist {
// Проекционные координаты локтя и кисти. Контакт задан относительно
// центра каждой подушки. Пока пальцы держат её, общей фазой управляет cup.
struct Reach {
    Point shoulder, elbow, wrist, start, joint, pivot;
    double grip, angle, wristBend;
    Part arm, hand;
    const Pose &pose;

    Reach(const Pose &motion, const Headphones &phones, double t, int side)
        :arm(side<0?Part::ArmLeft:Part::ArmRight),
         hand(side<0?Part::HandLeft:Part::HandRight),pose(motion) {
        const auto &s=pose.s;
        start=side<0?s.shoulderL:s.shoulderR;
        joint=side<0?s.elbowL:s.elbowR;
        pivot=side<0?s.wristL:s.wristR;
        shoulder=pose.vertex(arm,start);
        // Ладони сходятся на чашках одновременно, но начинают и
        // заканчивают движение с небольшим сдвигом по времени.
        if (t<.21) t+=side*.009*std::pow(std::sin(t*std::numbers::pi/.21),2);
        if (t>.735) t+=side*.011*std::pow(std::sin((t-.735)*std::numbers::pi/.265),2);
        Point rest=pose.vertex(hand,pivot);
        Point cup=phones.cup(pose,std::max(.21,t),side);
        double up=smooth(779,250,cup.y);
        double touch=smooth(.022,.215,t)*smooth(.988,.735,t);
        double lift=4*touch*(1-touch);
        double release=smooth(.735,.988,t);
        Point goal=cup+Point{side*(85.-45*up),25.+63*up};
        wrist=mix(rest,goal,touch);
        wrist.x+=side*lift*(t<.735?6.:50.-94.*release);
        wrist.y-=lift*10.;
        double u=smooth(840,226,wrist.y);
        double spread=156+41*u+27*std::sin(u*std::numbers::pi)+4*side;
        Point target=shoulder+Point{side*spread,193-163*u-29*std::pow(u,4)+5*side};
        grip=smooth(0,.202,t)*smooth(.998,.85,t);
        elbow=mix(pose.vertex(arm,joint),target,grip);
        double turn=smooth(.022,.213,t)*smooth(.989,.780,t);
        angle=side*turn*(1.88+.84*up);
        // Поворот распределён по обе стороны от запястья. У центра
        // предплечье и ладонь сближаются по касательной.
        Point v=rest-pose.vertex(arm,joint), w=wrist-elbow;
        double lowerAngle=std::atan2(cross(v,w),v.x*w.x+v.y*w.y);
        wristBend=.38*std::remainder(angle-lowerAngle,2*std::numbers::pi);
    }

    // Длина меняется только вдоль оси кости, толщина поперечного среза
    // сохраняется при выносе предплечья из плоскости экрана.
    Point segment(Point p, bool lower) const {
        Point a=lower?joint:start, b=lower?pivot:joint;
        Point P=lower?elbow:shoulder, Q=lower?wrist:elbow;
        Point v=pose.vertex(arm,p), A=pose.vertex(arm,a), B=pose.vertex(arm,b);
        Point r=B-A, d=Q-P;
        double h=std::hypot(r.x,r.y), k=std::hypot(d.x,d.y);
        Point axis=r*(1./h), along=d*(1./k);
        double t=(v.x-A.x)*axis.x+(v.y-A.y)*axis.y;
        double across=cross(axis,v-A);
        double length=t+(k-h)*std::clamp(t/h,0.,1.);
        Point q=P+along*length+Point{-along.y,along.x}*across;
        if (lower) {
            double dist=std::hypot(q.x-wrist.x,q.y-wrist.y);
            q=rotate(q,wrist,wristBend*smooth(63,5,dist));
        } else {
            double top=smooth(578,451,p.y);
            double root=smooth(62,8,std::abs(q.x-shoulder.x));
            q.y-=grip*top*(4.5+3.5*root*smooth(0,27,shoulder.y-q.y));
        }
        return q;
    }
    Point palm(Point p) const {
        Point d=pose.vertex(hand,p)-pose.vertex(hand,pivot);
        // Лёгкое сгибание дистальных фаланг вокруг чашки.
        double fold=smooth(75,150,d.y)*grip;
        d.y-=fold*14;
        d.x+=(arm==Part::ArmLeft?-1:1)*fold*7;
        double dist=std::hypot(d.x,d.y);
        return wrist+rotate(d,{0,0},angle-wristBend*smooth(55,5,dist));
    }
};

// Разделяем существующую текстуру руки в сгибе. Круглые припуски
// вращаются вокруг одного центра и остаются под смежной деталью.
struct Sleeves {
    std::unique_ptr<Mesh> upper, lower;

    Sleeves(const QImage &canvas, QRect r, Point elbow, Point wrist) {
        auto top=canvas, bottom=canvas;
        for (int y=r.top(); y<=r.bottom()+12; ++y) {
            for (int x=r.left()-3; x<=r.right()+3; ++x) {
                double d=std::hypot(x-elbow.x,y-elbow.y);
                auto fade=[&](QImage &img,double f) {
                    if (f<1.) img.setPixel(x,y,interpolate(0,img.pixel(x,y),unsigned(256*f+.5)));
                };
                if (y>elbow.y) fade(top,smooth(29.6,28,d));
                if (y<elbow.y) fade(bottom,smooth(29.6,28,d));
                if (y>wrist.y-5 && std::hypot(x-wrist.x,y-wrist.y)<16.5
                    && qAlpha(bottom.pixel(x,y))<255) {
                    int u=x+(x<wrist.x?2:-2);
                    auto color=canvas.pixel(u,int(wrist.y)-6);
                    if (qAlpha(color)>245) bottom.setPixel(x,y,color);
                }
            }
        }
        upper=std::make_unique<Mesh>(top,QRect(r.left(),r.top(),r.width(),int(elbow.y)+31-r.top()),6);
        lower=std::make_unique<Mesh>(bottom,QRect(r.left()-3,int(elbow.y)-31,r.width()+6,
                                int(wrist.y-elbow.y)+51),6);

    }

    // На краю припуска продолжаем тонкую линию руки. Внутреннюю
    // границу на сгибе и детали исходной туши оставляем как есть.
    static void outline(QImage &out,Point joint,int radius,double strength) {
        int cx=qRound(joint.x), cy=qRound(joint.y);
        for (int y=cy-radius;y<=cy+radius;y++) {
            auto line=reinterpret_cast<QRgb *>(out.scanLine(y));
            for (int x=cx-radius;x<=cx+radius;x++) {
                QRgb c=line[x];
                if (!qAlpha(c)) continue;
                int low=std::min({qAlpha(line[x-1]),qAlpha(line[x+1]),
                                  qAlpha(line[x-out.width()]),qAlpha(line[x+out.width()])});
                if (low==255) continue;
                double d=std::hypot(x-joint.x,y-joint.y);
                double w=.68*strength*smooth(radius,radius-8,d)*smooth(117,207,qRed(qUnpremultiply(c)));
                QColor ink(84,46,34,qAlpha(c));
                line[x]=interpolate(c,qPremultiply(ink.rgba()),unsigned(w*(255-low)+.5));
            }
        }
    }

    template<class Position>
    static void draw(QImage &out,const Mesh &m,Position position,bool wire) {
        std::vector<Point> pts;
        pts.reserve(m.uv.size());
        for (auto v:m.uv) {
            auto p=position(v);
            if (!(p.x>=0 && p.x<Rig::width && p.y>=0 && p.y<Rig::height))
                throw std::runtime_error("Рука вышла за пределы холста");
            pts.push_back(p);
        }
        m.paint(out,m.texture,pts);
        if (wire) {
            QPainter p(&out);
            p.setPen(QPen(QColor(48,225,199,124),.65));
            m.wire(p,pts);
        }
    }
};
}
