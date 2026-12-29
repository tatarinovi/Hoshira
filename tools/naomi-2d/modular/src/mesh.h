#pragma once

#include <QImage>
#include <QPainter>
#include <algorithm>
#include <array>
#include <cmath>
#include <stdexcept>
#include <vector>

namespace naomi {
struct Point {
    double x, y;
    Point operator+(Point b) const { return {x + b.x, y + b.y}; }
    Point operator-(Point b) const { return {x - b.x, y - b.y}; }
    Point operator*(double k) const { return {x * k, y * k}; }
    QPointF qt() const { return {x, y}; }
};

inline double cross(Point a, Point b) {
    return a.x * b.y - a.y * b.x;
}
inline double smooth(double a, double b, double x) {
    double f = std::clamp((x - a) / (b - a), 0., 1.);
    return f * f * (3 - 2 * f);
}
inline Point mix(Point a, Point b, double w) {
    return a + (b - a) * w;
}
inline Point rotate(Point p, Point joint, double angle) {
    Point d = p - joint;
    double s = std::sin(angle), c = std::cos(angle);
    return joint + Point{d.x * c - d.y * s, d.x * s + d.y * c};
}

constexpr auto format = QImage::Format_ARGB32_Premultiplied;
inline QImage clearImage(QSize size) {
    QImage im(size, format);
    im.fill(0);
    return im;
}

inline QRgb interpolate(QRgb a, QRgb b, unsigned t) {
    // Две пары каналов, цвета уже умножены на альфу.
    constexpr unsigned mask = 0xff00ff;
    auto lerp = [=](unsigned u, unsigned v) {
        return ((((u & mask) * (256 - t) + (v & mask) * t + 0x800080) >> 8) & mask);
    };
    return lerp(a, b) | (lerp(a >> 8, b >> 8) << 8);
}

inline QRgb sample(const QImage &im, double x, double y) {
    int u = int(x), v = int(y);
    auto a = reinterpret_cast<const QRgb *>(im.constScanLine(v)) + u;
    auto b = a + im.width();
    auto dx = unsigned((x - u) * 256 + .5), dy = unsigned((y - v) * 256 + .5);
    return interpolate(interpolate(a[0], a[1], dx), interpolate(b[0], b[1], dx), dy);
}

struct Mesh {
    struct Vertex {
        Point uv, xy;
    };
    struct Tri {
        int a, b, c;
    };
    QImage texture;
    QPoint origin;
    std::vector<Point> uv;
    std::vector<Tri> triangles;

    Mesh(const QImage &canvas, QRect bounds, int step) {
        // Реперные точки живут в координатах исходного холста.
        // Вокруг сетки оставляем прозрачную рамку для фильтра.
        QRect r = bounds.adjusted(-4, -4, 4, 4);
        origin = r.topLeft() - QPoint(2, 2);
        texture = canvas.copy(r.adjusted(-2, -2, 2, 2));
        int nx = (r.width() + step - 1) / step, ny = (r.height() + step - 1) / step;
        for (int j = 0; j <= ny; ++j) {
            for (int i = 0; i <= nx; ++i) {
                int x = std::min(i * step, r.width()), y = std::min(j * step, r.height());
                uv.push_back({double(x + r.x()), double(y + r.y())});
                if (!i || !j)
                    continue;
                bool ink = false;
                for (int v = (j - 1) * step + 1; v <= y + 3 && !ink; ++v) {
                    auto row = reinterpret_cast<const QRgb *>(texture.constScanLine(v));
                    for (int u = (i - 1) * step + 1; u <= x + 3; ++u) {
                        if (qAlpha(row[u])) {
                            ink = true;
                            break;
                        }
                    }
                }
                if (!ink)
                    continue;
                int d = int(uv.size()) - 1, a = d - nx - 2;
                triangles.push_back({a, a + 1, d});
                triangles.push_back({a, d, d - 1});
            }
        }
        if (triangles.empty())
            throw std::runtime_error("Пустая сетка");
    }

    // Полуоткрытые интервалы [left,right) и [top,bottom) исключают
    // двойное смешивание на смежных гранях. UV интерполируются барицентрически.
    static void raster(QImage &out, const QImage &src, Vertex a, Vertex b, Vertex c) {
        Point d = b.xy - a.xy, e = c.xy - a.xy;
        double det = cross(d, e);
        if (!(det > .02))
            throw std::runtime_error("Сетка вывернулась");
        Point du = ((b.uv - a.uv) * e.y - (c.uv - a.uv) * d.y) * (1 / det);
        Point dv = ((c.uv - a.uv) * d.x - (b.uv - a.uv) * e.x) * (1 / det);
        Point top = a.xy, mid = b.xy, bottom = c.xy;
        if (top.y > mid.y)
            std::swap(top, mid);
        if (mid.y > bottom.y)
            std::swap(mid, bottom);
        if (top.y > mid.y)
            std::swap(top, mid);
        auto span = [&](Point p, Point q) {
            int end = int(std::ceil(q.y));
            if (p.y < 0 || end > out.height())
                throw std::runtime_error("Выход сетки за холст по Y");
            for (int y = int(std::ceil(p.y)); y < end; ++y) {
                double x1 = top.x + (y - top.y) * (bottom.x - top.x) / (bottom.y - top.y);
                double x2 = p.x + (y - p.y) * (q.x - p.x) / (q.y - p.y);
                int from = int(std::ceil(std::min(x1, x2))), to = int(std::ceil(std::max(x1, x2)));
                if (from >= to)
                    continue;
                if (from < 0 || to > out.width())
                    throw std::runtime_error("Выход сетки за холст по X");
                auto row = reinterpret_cast<QRgb *>(out.scanLine(y));
                Point st = a.uv + du * (from - a.xy.x) + dv * (y - a.xy.y);
                for (int x = from; x < to; ++x, st = st + du) {
                    QRgb s = sample(src, st.x, st.y);
                    if (qAlpha(s) == 255 || !row[x])
                        row[x] = s;
                    else if (qAlpha(s)) {
                        unsigned f = 255 - qAlpha(s);
                        row[x] = s + interpolate(0, row[x], f + (f >> 7));
                    }
                }
            }
        };
        span(top, mid);
        span(mid, bottom);
    }

    void paint(QImage &frame, const QImage &art, const std::vector<Point> &points) const {
        auto vertex = [&](int n) {
            Point uv0 = uv[n] - Point{double(origin.x()), double(origin.y())};
            return Vertex{uv0, points[n]};
        };
        for (Tri tr : triangles)
            raster(frame, art, vertex(tr.a), vertex(tr.b), vertex(tr.c));
    }
    void wire(QPainter &painter, const std::vector<Point> &points) const {
        for (Tri t : triangles) {
            painter.drawLine(points[t.a].qt(), points[t.b].qt());
            painter.drawLine(points[t.b].qt(), points[t.c].qt());
            painter.drawLine(points[t.c].qt(), points[t.a].qt());
        }
    }
};
} // namespace naomi
