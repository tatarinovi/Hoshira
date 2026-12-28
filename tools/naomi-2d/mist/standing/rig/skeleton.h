#pragma once
#include "mesh.h"
#include "rig.h"
#include <QJsonArray>
#include <QJsonObject>
#include <numbers>

namespace mist {
enum class Part {
    HairBack, Neck, LegRight, SandalRight, LegLeft, SandalLeft,
    ArmLeft, HandLeft, ArmRight, HandRight, Torso, Skirt,
    Portrait, Fringe, LockLeft, LockRight, Bang, Braid, Bow
};
inline const QStringList names{
    "HairBack","Neck","LegRight","SandalRight","LegLeft","SandalLeft",
    "ArmLeft","HandLeft","ArmRight","HandRight","Torso","Skirt",
    "Portrait","Fringe","LockLeft","LockRight","Bang","Braid","Bow"
};

inline double value(const QJsonObject &o, QString key, double lo, double hi) {
    double f=o[key].toDouble(lo-1);
    if (f<lo || f>hi) throw std::runtime_error(("Неверное значение " + key).toStdString());
    return f;
}

struct Anchors {
    Point waist,neck,head,ribbon,shoulderL,shoulderR,elbowL,elbowR,
          wristL,wristR,kneeL,kneeR,ankleL,ankleR;
    explicit Anchors(const QJsonObject &o) {
        auto joint=[&](QString key) {
            auto a=o["anchors"].toObject()[key].toArray();
            if (a.size()!=2 || !a[0].isDouble() || !a[1].isDouble() ||
                !QRectF(0,0,Rig::width,Rig::height).contains(QPointF(a[0].toDouble(),a[1].toDouble())))
                throw std::runtime_error(("Неверная привязка "+key).toStdString());
            return Point{a.at(0).toDouble(), a.at(1).toDouble()};
        };
        waist=joint("waist"); neck=joint("neck"); head=joint("head"); ribbon=joint("ribbon");
        shoulderL=joint("shoulderL"); shoulderR=joint("shoulderR");
        elbowL=joint("elbowL"); elbowR=joint("elbowR");
        wristL=joint("wristL"); wristR=joint("wristR");
        kneeL=joint("kneeL"); kneeR=joint("kneeR");
        ankleL=joint("ankleL"); ankleR=joint("ankleR");
    }
};
}
