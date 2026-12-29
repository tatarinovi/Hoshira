#pragma once
#include "motion.h"
#include "head_blink.h"
#include <QDir>
#include <iostream>

namespace naomi {
constexpr QSize canvas{640, 1080}, frameSize{800, 1120};
inline QRect bounds(const QImage &im, int grid) {
    int x0 = im.width(), y0 = im.height(), x1 = 0, y1 = 0;
    for (int y = 0; y < im.height(); y++) {
        auto row = reinterpret_cast<const QRgb *>(im.constScanLine(y));
        for (int x = 0; x < im.width(); x++) {
            if (!qAlpha(row[x]))
                continue;
            x0 = std::min(x0, x);
            y0 = std::min(y0, y);
            x1 = std::max(x1, x);
            y1 = std::max(y1, y);
        }
    }
    if (x0 > x1 || y0 > y1)
        throw std::runtime_error("Слой полностью прозрачен");
    // Mesh adds a four-pixel gutter. Align all related grids to common axes.
    return QRect(QPoint((x0 - 4) / grid * grid + 4, (y0 - 4) / grid * grid + 4), QPoint(x1 + 2, y1 + 2));
}

inline QImage png(const QString &file) {
    QImage src(file);
    if (src.size() != canvas || !src.hasAlphaChannel())
        throw std::runtime_error("Неверный слой " + file.toStdString());
    return src.convertToFormat(format);
}
inline void save(const QImage &im, QString file) {
    if (!im.save(file))
        throw std::runtime_error(file.toStdString());
}

inline QImage dyed(const QImage &art, const QImage &mask, const QColor &accent) {
    QImage result = art;
    const double lum = .25 * accent.red() + .65 * accent.green() + .1 * accent.blue();
    for (int y = 0; y < art.height(); y++) {
        auto row = reinterpret_cast<QRgb *>(result.scanLine(y));
        for (int x = 0; x < art.width(); x++) {
            if (!qAlpha(row[x]))
                continue;
            double m = qAlpha(mask.pixel(x, y)) / 255.;
            if (m == 0.)
                continue;
            auto c = qUnpremultiply(row[x]);
            double l = .25 * qRed(c) + .65 * qGreen(c) + .1 * qBlue(c);
            // Transport light and shadow along the target colour ramp.
            double tone = std::clamp(l / 185., 0., 1.);
            double spec = std::clamp((l - 185.) / 70., 0., 1.);
            auto channel = [&](int v, int color) {
                double diffuse = color * tone + .19 * (l - tone * lum);
                return qRound(
                    std::clamp(std::lerp(double(v), std::lerp(diffuse, 255., spec), m), 0., 255.));
            };
            row[x] = qPremultiply(qRgba(channel(qRed(c), accent.red()), channel(qGreen(c), accent.green()),
                                        channel(qBlue(c), accent.blue()), qAlpha(c)));
        }
    }
    return result;
}

struct Surface {
    int order;
    QString id;
    Skin binding;
    Mesh mesh;
    QImage mask;
    QColor tint;
    QImage tinted;
};
struct Rig {
    Definition d;
    QImage eyes;
    std::vector<Surface> layers;
    int faces = 0;
    explicit Rig(const QString &root, QString outfit = "cargo", QString upper = "top",
                 Hands hands = Hands::Relaxed)
        : d(root, outfit, upper, hands) {
        const std::map<QString, Skin> bindings{
            {"arm_l", Skin::ArmL},     {"arm_r", Skin::ArmR},      {"body", Skin::Body},
            {"head", Skin::Head},      {"back", Skin::Back},       {"ear_l", Skin::LeftEar},
            {"ear_r", Skin::RightEar}, {"lock_l", Skin::LeftLock}, {"lock_r", Skin::RightLock},
            {"fringe", Skin::Fringe},  {"pendant", Skin::Pendant}, {"strap", Skin::Strap},
            {"coat", Skin::Coat},      {"skirt", Skin::Skirt},     {"sleeve_l", Skin::SleeveL},
            {"sleeve_r", Skin::SleeveR}, {"tail_back", Skin::TailBack}, {"tail_front", Skin::TailFront}};
        auto source = [&](const QString &file) { return png(root + "/art/" + file + ".png"); };
        std::set<int> orders;
        std::set<QString> names;
        for (auto row : d.surfaces) {
            auto a = row.toArray();
            auto name = a.at(1).toString();
            auto key = a.at(2).toString();
            int grid = a.at(3).toInt(), z = a.at(0).toInt();
            if (!bindings.contains(key) || grid < 2 || grid > 16 || !orders.insert(z).second ||
                !names.insert(name).second)
                throw std::runtime_error("Неверная поверхность " + name.toStdString());
            auto im = clearImage(canvas);
            {
                QPainter p(&im);
                for (auto f : a.at(4).toArray())
                    if (!d.hide.contains(f.toString()))
                        p.drawImage(0, 0, source(f.toString()));
            }
            if (name == "eyes")
                eyes = im;
            Mesh m(im, bounds(im, grid), grid);
            faces += m.triangles.size();
            QImage mask;
            if (a.size() > 5) {
                mask = source(a.at(5).toString()).copy(QRect(m.origin, m.texture.size()));
                if (QRect(m.origin, m.texture.size()).y() < 200)
                    throw std::runtime_error("Акцент не должен попадать на голову");
            }
            layers.push_back({z, name, bindings.at(key), std::move(m), mask, {}, {}});
        }
        std::sort(layers.begin(), layers.end(),
                  [](const auto &a, const auto &b) { return a.order < b.order; });
    }

    QImage draw(double seconds, Control c, bool wire = false, double *smallest = nullptr) {
        Pose pose(d, seconds, c);
        QImage output = clearImage(frameSize);
        for (auto &layer : layers) {
            auto &m = layer.mesh;
            std::vector<Point> points;
            points.reserve(m.uv.size());
            for (auto p : m.uv)
                points.push_back(pose.at(layer.binding, p) + margin);
            if (smallest)
                for (auto [i, j, k] : m.triangles) {
                    double area = cross(points[j] - points[i], points[k] - points[i]);
                    double bind = cross(m.uv[j] - m.uv[i], m.uv[k] - m.uv[i]);
                    *smallest = std::min(*smallest, area / bind);
                    if (area < .02)
                        throw std::runtime_error("Инверсия " + layer.id.toStdString() +
                                                 " t=" + std::to_string(seconds));
                }
            QImage texture = m.texture;
            if (layer.id == "eyes" && pose.blink > 0)
                texture = blinkEyes(eyes, pose.blink).copy(QRect(m.origin, m.texture.size()));
            if (!layer.mask.isNull() && c.tint > 0) {
                if (layer.tinted.isNull() || layer.tint != c.accent) {
                    layer.tinted = dyed(m.texture, layer.mask, c.accent);
                    layer.tint = c.accent;
                }
                if (c.tint >= 1)
                    texture = layer.tinted;
                else {
                    unsigned w = qRound(c.tint * 256);
                    for (int y = 0; y < texture.height(); y++) {
                        auto px = reinterpret_cast<QRgb *>(texture.scanLine(y));
                        auto to = reinterpret_cast<const QRgb *>(layer.tinted.constScanLine(y));
                        for (int x = 0; x < texture.width(); x++)
                            px[x] = interpolate(px[x], to[x], w);
                    }
                }
            }
            m.paint(output, texture, points);
            if (wire) {
                QPainter p(&output);
                p.setPen(QPen(QColor(87, 244, 208, 96), .6));
                m.wire(p, points);
            }
        }
        if (wire) {
            QPainter p(&output);
            p.setRenderHint(QPainter::Antialiasing);
            auto pos = [&](const QString &id) {
                auto s = Skin::Body;
                if (id.startsWith("elbow") || id.startsWith("wrist") || id == "band")
                    s = id.endsWith("_l") ? Skin::ArmL : Skin::ArmR;
                if (id.startsWith("eye") || id.startsWith("ear") || id == "head" || id == "crown")
                    s = Skin::Head;
                return (pose.at(s, d.joint(id)) + margin).qt();
            };
            p.setPen(QPen(QColor("#562665"), 4.5, Qt::SolidLine, Qt::RoundCap));
            for (auto &[id, j] : d.bones)
                if (!j.parent.isEmpty())
                    p.drawLine(pos(j.parent), pos(id));
            p.setPen(QPen(QColor("#fff7bd"), 2, Qt::SolidLine, Qt::RoundCap));
            for (auto &[id, j] : d.bones)
                if (!j.parent.isEmpty())
                    p.drawLine(pos(j.parent), pos(id));
            p.setBrush(QColor("#ffb753"));
            p.setPen(QPen(QColor("#572767"), 1.8));
            for (auto &[id, j] : d.bones)
                p.drawEllipse(pos(id), 4.4, 4.4);
        }
        return output;
    }
};
} // namespace naomi
