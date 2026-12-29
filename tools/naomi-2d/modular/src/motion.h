#pragma once
#include "mesh.h"
#include <QJsonArray>
#include <QJsonObject>
#include <QFile>
#include <QJsonDocument>
#include <map>
#include <numbers>
#include <set>

namespace naomi {
constexpr double rad = std::numbers::pi / 180;
constexpr Point margin{80, 20};
struct Control {
    double idle = 1, rest = 1, flex = 0, blink = 0;
    double tint = 0;
    QColor accent{"#a8e6d2"};
};

inline QJsonObject readJson(const QString &file) {
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly))
        throw std::runtime_error(file.toStdString());
    auto data = QJsonDocument::fromJson(f.readAll()).object();
    if (data["version"].toInt() != 1)
        throw std::runtime_error("Версия файла рига");
    return data;
}

enum class Skin {
    Body,
    Head,
    Back,
    LeftEar,
    RightEar,
    LeftLock,
    RightLock,
    Fringe,
    ArmL,
    ArmR,
    Strap,
    Pendant,
    SleeveL, SleeveR, Coat, Skirt, TailBack, TailFront
};
struct Bone {
    QString parent;
    Point pivot;
};
enum class Hands { Relaxed, Open };
struct Definition {
    std::map<QString, Bone> bones;
    int fps, seconds;
    double lift, weight, roll, lag, tips, rest, forearm, bend;
    std::vector<std::array<double, 4>> blinks, ears;
    QJsonArray surfaces;
    std::set<QString> hide, wardrobe;
    Point joint(const QString &key) const { return bones.at(key).pivot; }

    Definition(const QString &dir, const QString &outfit, const QString &upper, Hands hands) {
        auto skeleton = readJson(dir + "/skeleton.json");
        auto idle = readJson(dir + "/idle.json");
        auto loadBones = [&](QJsonArray a) {
            for (auto row : a) {
                auto b = row.toArray();
                auto parent = b.at(1).toString();
                if (b.size() != 4 || (!parent.isEmpty() && !bones.contains(parent)))
                    throw std::runtime_error("Неверная связь суставов");
                auto id = b.at(0).toString();
                if (!bones.emplace(id, Bone{parent, {b.at(2).toDouble(), b.at(3).toDouble()}}).second)
                    throw std::runtime_error("Повторная опора");
            }
        };
        loadBones(skeleton["bones"].toArray());
        surfaces = skeleton["surfaces"].toArray();
        auto handsKey = hands == Hands::Open ? "bind" : "idle";
        for (auto row : skeleton["hands"].toObject()[handsKey].toArray())
            surfaces.append(row);
        if (!outfit.isEmpty()) {
            auto cloth = readJson(dir + "/" + outfit + ".json");
            loadBones(cloth["attachments"].toArray());
            if (cloth.contains("uppers") && !cloth["uppers"].toObject().contains(upper))
                throw std::runtime_error("Неизвестный верх");
            auto wear = [&](QJsonValue row) {
                wardrobe.insert(row.toArray().at(1).toString());
                surfaces.append(row);
            };
            if (cloth.contains("uppers"))
                wear(cloth["uppers"].toObject()[upper]);
            for (auto row : cloth["surfaces"].toArray())
                wear(row);
            for (auto layer : cloth["hide"].toArray())
                hide.insert(layer.toString());
        }
        auto value = [&](QString key, double max) {
            double v = idle[key].toDouble(-1);
            if (v < 0 || v > max)
                throw std::runtime_error(key.toStdString());
            return v;
        };
        seconds = int(value("seconds", 30));
        fps = int(value("fps", 60));
        if (seconds < 1 || fps < 1)
            throw std::runtime_error("Хронометраж");
        lift = value("lift", 8);
        weight = value("weight", 16);
        roll = rad * value("headRoll", 5);
        lag = value("hairLag", .6);
        tips = value("tips", 6);
        rest = rad * value("shoulderRest", 20);
        forearm = rad * value("elbowRest", 8);
        bend = rad * value("bendLimit", 85);
        auto events = [](QJsonArray rows, auto &list) {
            for (auto item : rows) {
                auto a = item.toArray();
                if (a.size() != 4 || a[2].toDouble() <= 0 || a[3].toDouble() <= 0)
                    throw std::runtime_error("Событие цикла");
                list.push_back({a[0].toDouble(), a[1].toDouble(), a[2].toDouble(), a[3].toDouble()});
            }
        };
        events(idle["blinks"].toArray(), blinks);
        events(idle["ears"].toArray(), ears);
    }
};

struct Pose {
    const Definition &d;
    Control k;
    double t, breathe, step, nod, roll, yaw, blink, swing, lag;
    Point pelvis, chest, head;
    Point waistAt, chestAt, rootAt, headAt;
    struct Arm {
        Point shoulder, elbow, wrist;
        double angle, flex, curl;
    } arms[2];
    double ears[2]{};
    static double support(double u) {
        return .89 * std::sin(u - .46) + .115 * std::sin(3 * u - 1.42) + .085 * std::sin(2 * u + .28);
    }
    static double tilt(double u) {
        return .72 * std::sin(u - .22) + .23 * std::sin(2 * u + .85) + .12 * std::sin(3 * u - .16);
    }
    Pose(const Definition &data, double secs, Control c) : d(data), k(c) {
        double omega = 2 * std::numbers::pi / d.seconds;
        t = omega * std::remainder(secs, double(d.seconds));
        double cycle = 2 * t + .28 * std::sin(t - .67);
        breathe = k.idle * (.89 * std::sin(cycle) + .13 * std::sin(2 * cycle + .24));
        step = k.idle * support(t);
        blink = k.blink;
        for (auto [center, close, hold, open] : d.blinks) {
            double dt = std::remainder(secs - center, double(d.seconds));
            blink = std::max(blink, c.idle * smooth(-close - hold / 2, -hold / 2, dt) *
                                        smooth(open + hold / 2, hold / 2, dt));
        }
        for (auto [time, side, length, angle] : d.ears) {
            double u = std::remainder(secs - time, double(d.seconds)) / length;
            if (u < 0 || u > 1)
                continue;
            double flick =
                smooth(0, .23, u) * smooth(.65, .24, u) - .27 * smooth(.43, .65, u) * smooth(1, .65, u);
            ears[side > 0] += k.idle * angle * rad * flick;
        }
        waistAt = d.joint("waist");
        chestAt = d.joint("chest");
        rootAt = d.joint("pelvis");
        headAt = d.joint("head");
        pelvis = {d.weight * step, -1.1 * step * step - .24 * breathe};
        chest = {d.weight * .70 * k.idle * support(t - .13) + .67 * breathe,
                 pelvis.y - d.lift * breathe - .9 * k.flex};
        lag = omega * d.lag;
        roll = d.roll * k.idle * tilt(t);
        yaw = .06 * k.idle * (.75 * std::sin(t - .6) + .25 * std::sin(3 * t + .47));
        nod = .024 * k.idle * std::sin(2 * t - .39);
        head = chest + Point{1.75 * k.idle * std::sin(t - .71), .8 * k.idle * std::sin(2 * t - .3)};
        swing =
            k.idle * d.tips *
            (.72 * std::sin(2 * t - 2 * lag) + .28 * std::sin(3 * t - 3 * lag + .35) - .58 * tilt(t - lag));
        for (int i = 0; i < 2; i++) {
            double side = i ? 1 : -1;
            auto suffix = i ? "_r" : "_l";
            arms[i] = {d.joint(QString("shoulder") + suffix),
                       d.joint(QString("elbow") + suffix),
                       d.joint(QString("wrist") + suffix),
                       side * (d.rest * k.rest + .008 * k.idle * std::sin(2 * t - .7 + side * .48)) +
                           .006 * k.idle * std::sin(t - .6) - (i ? .105 * k.flex : 0.),
                       side * d.forearm * k.rest + .008 * k.idle * std::sin(2 * t - 1.1 + side * .76) -
                           (i ? d.bend * k.flex : 0.),
                       .014 * k.idle * std::sin(2 * t - 1.32 + side * .83) + side * .24 * k.rest +
                           (i ? .19 * k.flex : 0.)};
        }
    }
    Point skull(Point p, double depth) const {
        // Orthographic yaw of a gently convex portrait, common to both eyes.
        double x = p.x - headAt.x, y = p.y - 133;
        double z = depth - .0017 * x * x - .0012 * y * y;
        Point q = p + Point{x * (std::cos(yaw) - 1) + z * std::sin(yaw),
                            y * (std::cos(nod) - 1) - z * std::sin(nod)};
        return rotate(q, headAt, roll) + head;
    }
    Point body(Point p) const {
        double y = p.y;
        if (y > rootAt.y) {
            int i = p.x >= rootAt.x;
            auto knee = d.joint(i ? "knee_r" : "knee_l"), foot = d.joint(i ? "ankle_r" : "ankle_l");
            Point drift = pelvis * (1. - smooth(rootAt.y + 18, foot.y - 52, y));
            drift.x += 1.5 * step * (i ? 1 : -1) * smooth(rootAt.y + 32, knee.y, y) *
                       smooth(foot.y - 55, knee.y, y);
            return p + drift;
        }
        double rib = smooth(waistAt.y + 39, chestAt.y - 27, y);
        Point move = mix(pelvis, chest, rib);
        double dx = p.x - chestAt.x;
        double volume = smooth(212, 286, y) * smooth(waistAt.y + 25, 307, y);
        move.x += dx * breathe * (.021 * volume - .009 * smooth(337, 401, y) * smooth(471, 401, y));
        move.y += dx * .009 * step * (rib - .49) + volume * breathe * (y - chestAt.y) * .011;
        Point q = p + move;
        if (y < 238)
            q = mix(q, skull(p, 4), smooth(238, 181, y));
        return q;
    }
    static double axial(Point v, Point axis) {
        return (v.x * axis.x + v.y * axis.y) / std::hypot(axis.x, axis.y);
    }
    Point arm(Point p, int i) const {
        auto &a = arms[i];
        auto joint = a.shoulder;
        // Smooth bend across the elbow and wrist. Distances are measured
        // along the rest bone, so the inside crease follows its own tangent.
        double e = axial(p - a.elbow, a.wrist - joint);
        double wrist = axial(p - a.wrist, a.wrist - a.elbow);
        auto q = rotate(p, a.wrist, a.curl * smooth(-18, 20, wrist));
        q = rotate(q, a.elbow, a.flex * smooth(-39, 39, e));
        double w = smooth(243, 316, p.y);
        q = rotate(q, joint, a.angle * w);
        auto move = body(joint) - joint;
        return q + mix(body(p) - p, move, smooth(251, 338, p.y));
    }
    Point at(Skin kind, Point p) const {
        switch (kind) {
        case Skin::Body:
            return body(p);
        case Skin::ArmL:
        case Skin::ArmR:
            return arm(p, kind == Skin::ArmR);
        case Skin::Head:
            return skull(p, 22);
        case Skin::Back:
            return skull(p, -6) + Point{swing * .75 * smooth(107, 211, p.y), 0};
        case Skin::LeftEar:
        case Skin::RightEar: {
            int right = kind == Skin::RightEar;
            double side = right ? 1 : -1;
            auto base = d.joint(right ? "ear_r" : "ear_l");
            double u = smooth(base.y + 6, base.y - 37, p.y);
            double turn = side * (ears[right] + k.idle * .021 * std::sin(3 * t - side * .62));
            auto q = rotate(p, base, turn * u);
            q.y += 1.85 * u * std::abs(ears[right]) / .16;
            return skull(q, -2.);
        }
        case Skin::LeftLock:
        case Skin::RightLock: {
            double side = kind == Skin::LeftLock ? -1 : 1;
            double w = smooth(109, 211, p.y);
            p.x += w * (swing + side * 1.25 * k.idle * std::sin(3 * t - lag + side * .7));
            p.y += w * (.82 * k.idle * std::sin(2 * t - lag + .48 * side) - .33 * side * swing);
            return skull(p, 13.);
        }
        case Skin::Fringe: {
            double w = smooth(67, 142, p.y);
            p.x += w * (.28 * swing + .4 * k.idle * std::sin(3 * t + .46));
            p.y += w * .42 * breathe;
            return skull(p, 20.);
        }
        case Skin::SleeveL:
        case Skin::SleeveR: {
            // The bell hangs from the posed shoulder. Both lips of the cuff
            // sample the same cloth field, with the forearm between them.
            int right = kind == Skin::SleeveR;
            double side = right ? 1 : -1;
            const auto &a = arms[right];
            double w = smooth(249, 499, p.y);
            double turn = a.angle - side * d.rest * k.rest;
            Point q = rotate(p, a.shoulder, turn * w);
            q.x += w * k.idle * (1.9 * std::sin(2 * t - 1.24 + .4 * side) - .68 * tilt(t - lag));
            q.y += w * (.46 * breathe - side * step * .7);
            return q + mix(body(p) - p, body(a.shoulder) - a.shoulder, .64 * w);
        }
        case Skin::Coat:
        case Skin::Skirt: {
            double w = smooth(408, 584, p.y);
            double delay = (kind == Skin::Coat ? .44 : .24) * w;
            return body(p) + Point{w * d.weight * k.idle * (support(t - delay) - support(t)),
                                   w * step * (p.x - 320.) * .007};
        }
        case Skin::TailBack:
        case Skin::TailFront: {
            bool longTail = kind == Skin::TailBack;
            double w = smooth(d.joint("knot").y, longTail ? 640 : 560, p.y);
            double u = t - w * (longTail ? .61 : .41);
            double swing = (longTail ? 5.6 : 3.8) * std::sin(u - .9) + 1.3 * std::sin(2 * u);
            return body(p) + Point{w * swing * k.idle, w * (.74 * step - .38 * breathe)};
        }
        case Skin::Strap: {
            double w = smooth(d.joint("ring").y, 622, p.y);
            return body(p) + Point{w * (3.4 * k.idle * std::sin(t - .73) + 1.2 * breathe), .52 * w * step};
        }
        case Skin::Pendant: {
            double w = smooth(d.joint("pendant").y - 3, 244, p.y);
            return body(p) + Point{w * k.idle * std::sin(2 * t - .6) * .75, w * breathe * .35};
        }
        }
        throw std::runtime_error("Неизвестная привязка");
    }
};
} // namespace naomi
