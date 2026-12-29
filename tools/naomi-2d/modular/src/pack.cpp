#include "rig.h"
#include <QTextStream>
#include <numeric>

using namespace naomi;

namespace {
// Keys are vertex offsets, never film frames. The first key places the arms
// in the relaxed stance. The other keys use greater subpixel precision.
constexpr int rate = 16;
constexpr int stride = 2048;
constexpr int eyelidSteps = 16;
constexpr int gutter = 12;

QRgb pack(Point p, int precision) {
    int x = qRound(p.x * precision) + 2048, y = qRound(p.y * precision) + 2048;
    if (std::min(x, y) < 0 || std::max(x, y) > 4095)
        throw std::runtime_error("Смещение вершины вышло за пределы таблицы");
    return qRgb(x >> 4, y >> 4, ((x & 15) << 4) | (y & 15));
}
struct Tile {
    Surface *layer;
    QRect box;
    QPoint offset;
    int step, first;
    int columns() const { return box.width() / step; }
    int rows() const { return box.height() / step; }
    int count() const { return (columns() + 1) * (rows() + 1); }
    int height() const { return box.height() * (layer->id == "eyes" ? eyelidSteps + 1 : 1); }
};

void build(const QString &root, const QString &out) {
    Rig model(root), tank(root, "cargo", "tank"), iris(root, "iris");
    // The outfit hides just the feet. Keep them separate for undressing.
    QImage feet = clearImage(canvas);
    {
        QPainter painter(&feet);
        // A hard cut leaves a translucent stripe after minification. Share
        // the last strip of each calf with its foot across the mip levels.
        for (const auto &leg : {"/art/body/calf_l.png", "/art/body/calf_r.png"}) {
            QRect seam(0, 918, canvas.width(), 16);
            painter.drawImage(seam, png(root + leg), seam);
        }
        for (const auto &key : model.d.hide)
            painter.drawImage(0, 0, png(root + "/art/" + key + ".png"));
    }
    Surface bare{21, "feet", Skin::Body, Mesh(feet, bounds(feet, 5), 5), {}, {}, {}};
    auto grip = [&](QString id) {
        auto art = png(root + "/art/body/" + id + ".png");
        return Surface{41, id, Skin::Body, Mesh(art, bounds(art, 4), 4), {}, {}, {}};
    };
    auto gripL = grip("grip_l"), gripR = grip("grip_r");
    // Socket overdraw behind the rotating shoulder, hidden at rest.
    QImage caps = clearImage(canvas);
    {
        QPainter pen(&caps);
        pen.setRenderHint(QPainter::Antialiasing);
        pen.setPen(Qt::NoPen);
        for (int x : {249,389}) {
            QRadialGradient tone(QPointF(x,247),42);
            tone.setColorAt(0,QColor(255,216,199));
            tone.setColorAt(1,QColor(247,184,161));
            pen.setBrush(tone);
            pen.drawEllipse(QPointF(x,259),22,31);
        }
    }
    Surface socket{8,"socket", Skin::Body, Mesh(caps,bounds(caps,4),4),{},{},{}};
    auto earpiece = [&](QString id, int z, Skin binding) {
        auto im = png(root + "/art/headset/" + id + ".png");
        return Surface{z,id,binding,Mesh(im,bounds(im,4),4),{},{},{}};
    };
    std::vector<Surface> headset{
        earpiece("band",66,Skin::Head), earpiece("neck_l",67,Skin::Body), earpiece("neck_r",68,Skin::Body),
        earpiece("worn_l",69,Skin::Head), earpiece("worn_r",70,Skin::Head),
        earpiece("hold_l",71,Skin::Head), earpiece("hold_r",72,Skin::Head)};
    // Independent depth pass for each folded forearm. Sample the same
    // arm ink, rounding only the underside of the elbow exposed in flexion.
    for (int side : {-1,1}) {
        QString suffix = side < 0 ? "_l" : "_r";
        auto im=png(root+"/art/body/upper"+suffix+".png");
        QPainter pen(&im);
        pen.drawImage(0,0,png(root+"/art/body/lower"+suffix+".png"));
        pen.end();
        auto e=model.d.joint("elbow"+suffix);
        for(int y=200;y<530;y++)
            for(int x=0;x<im.width();x++) {
                double dx=x-e.x, dy=y-e.y;
                double a=dx*.57*side+dy*.82;
                if(a>=0) continue;
                double r=std::hypot(dx,dy);
                if(r>=18.) im.setPixel(x,y,0);
                else if(r>16.) im.setPixel(x,y,interpolate(im.pixel(x,y),qRgb(134,75,64),
                                                            qRound((r-16)*103)));
            }
        headset.push_back(Surface{73,"reach"+suffix,side<0?Skin::ArmL:Skin::ArmR,
                                  Mesh(im,bounds(im,4),4),{},{},{}});
    }
    // A single set of skin, face and hand tiles shared by all garments.
    if (model.d.hide != iris.d.hide)
        throw std::runtime_error("Проверьте группы скрываемых слоёв");
    std::vector<Tile> tiles;
    int vertices = 0;
    auto add = [&](Surface &s) {
        auto &m = s.mesh;
        int step = s.binding == Skin::Body ? 10 : s.order >= 3 && s.order < 60 ? 8 : 5;
        auto lower = [&](int x) { return (x - gutter) / step * step; };
        auto upper = [&](int x, int l) { return ((x + gutter + step - 1) / step) * step - l; };
        int x = lower(m.origin.x()), y = lower(m.origin.y());
        QRect box(x, y, upper(m.origin.x() + m.texture.width(), x),
                  upper(m.origin.y() + m.texture.height(), y));
        tiles.push_back({&s, box, {}, step, vertices});
        vertices += tiles.back().count();
    };
    for (auto &s : model.layers) {
        add(s);
        if (s.id == "body")
            add(bare);
        if (s.id == "top")
            for (auto &alt : tank.layers)
                if (alt.id == "tank")
                    add(alt);
    }
    add(socket);
    for(auto &piece:headset) add(piece);
    add(gripL);
    add(gripR);
    for (auto &s : iris.layers)
        if (iris.d.wardrobe.contains(s.id) && !model.d.wardrobe.contains(s.id))
            add(s);
    std::stable_sort(tiles.begin(), tiles.end(),
                     [](const Tile &a, const Tile &b) { return a.layer->order < b.layer->order; });
    std::vector<int> order(tiles.size());
    std::iota(order.begin(), order.end(), 0);
    std::stable_sort(order.begin(), order.end(),
                     [&](int a, int b) { return tiles[a].height() > tiles[b].height(); });
    // Place tallest rectangles first in the lowest available column.
    constexpr int width = 1536;
    std::array<int, width> skyline{};
    for (auto index : order) {
        auto &tile = tiles[index];
        int w = tile.box.width(), best = 2049, x = 0;
        for (int i = 0; i + w <= width; i += 4) {
            int y = *std::max_element(skyline.begin() + i, skyline.begin() + i + w);
            if (y < best) {
                best = y;
                x = i;
            }
        }
        if (best + tile.height() > 2048)
            throw std::runtime_error("Переполнен атлас");
        tile.offset = {x, best};
        std::fill_n(skyline.begin() + x, w, best + tile.height());
    }
    const int rows = (vertices + stride - 1) / stride, count = model.d.seconds * rate;
    if (rows * (count + 1) > 2048)
        throw std::runtime_error("Переполнена таблица поз");
    QImage atlas = clearImage({width, *std::max_element(skyline.begin(), skyline.end())});
    QImage keys(stride, rows * (count + 1), QImage::Format_RGB32);
    keys.fill(Qt::black);
    QPainter art(&atlas);
    QJsonArray parts;
    auto animation = [&](const Definition &d) {
        std::vector<Pose> keys;
        for (int k = 0; k < count; ++k)
            keys.emplace_back(d, double(k) / rate, Control{});
        return keys;
    };
    auto cargoMotion = animation(model.d), irisMotion = animation(iris.d);
    auto group = [&](const Surface &s) -> QString {
        if (s.id == "ear_l" || s.id == "ear_r") return "ears";
        if (s.id == "socket") return "socket";
        if (s.order >= 66) return "headset";
        if (s.id.startsWith("grip_")) return "grip";
        if (s.id == "feet") return "base";
        if (s.id == "top" || s.id == "tank") return s.id;
        if (iris.d.wardrobe.contains(s.id))
            return model.d.wardrobe.contains(s.id) ? "dressed" : "iris";
        return model.d.wardrobe.contains(s.id) ? "cargo" : "";
    };
    for (auto &tile : tiles) {
        auto &s = *tile.layer;
        auto &m = s.mesh;
        auto box = tile.box;
        const auto &motion = group(s) == "iris" ? irisMotion : cargoMotion;
        auto dest = tile.offset + m.origin - box.topLeft();
        art.drawImage(dest, m.texture);
        if (s.id == "eyes") {
            for (int i = 1; i <= eyelidSteps; ++i) {
                auto blink = blinkEyes(model.eyes, double(i) / eyelidSteps);
                art.drawImage(dest + QPoint(0, i * box.height()),
                              blink.copy(QRect(m.origin, m.texture.size())));
            }
        }
        int v = tile.first;
        for (int y = 0; y <= tile.rows(); ++y)
            for (int x = 0; x <= tile.columns(); ++x, ++v) {
                Point p{double(box.x() + x * tile.step), double(box.y() + y * tile.step)};
                Point base = motion.front().at(s.binding, p);
                keys.setPixel(v % stride, v / stride, pack(base - p, 8));
                for (int k = 0; k < count; ++k)
                    keys.setPixel(v % stride, (k + 1) * rows + v / stride,
                                  pack(motion[k].at(s.binding, p) - base, 64));
            }
        parts.append(QJsonObject{{"id", s.id},
                                 {"x", box.x()},
                                 {"y", box.y()},
                                 {"w", box.width()},
                                 {"h", box.height()},
                                 {"u", tile.offset.x()},
                                 {"v", tile.offset.y()},
                                 {"nx", tile.columns()},
                                 {"ny", tile.rows()},
                                 {"start", tile.first},
                                 {"group", group(s)}});
    }
    art.end();
    save(atlas, out + "/art.png");
    save(keys, out + "/keys.png");
    // Static previews and software rendering still use interchangeable
    // layers. The same body is shared between both outfits.
    auto snapshot = [&](Rig r, QString name, auto keep) {
        std::erase_if(r.layers, [&](const Surface &s) { return !keep(s); });
        save(r.draw(.63, {}).copy(190, 26, 420, 1044), out + "/" + name + ".png");
    };
    auto hands = [](const Surface &s) { return s.order >= 42 && s.order <= 45; };
    snapshot(model, "ears", [&](const Surface &s) { return group(s) == "ears"; });
    snapshot(model, "base", [&](const Surface &s) { return group(s).isEmpty() && !hands(s); });
    snapshot(model, "hands", hands);
    model.layers.push_back(bare);
    snapshot(model, "feet", [](const Surface &s) { return s.id == "feet"; });
    model.layers.pop_back();
    snapshot(model, "cargo", [&](const Surface &s) {
        return (group(s) == "cargo" && s.id != "bracelet") || group(s) == "dressed";
    });
    snapshot(model, "bracelet", [](const Surface &s) { return s.id == "bracelet"; });
    snapshot(iris, "lining", [](const Surface &s) { return s.id == "haori_back"; });
    snapshot(iris, "iris", [&](const Surface &s) {
        return iris.d.wardrobe.contains(s.id) && s.order > 3 && s.order < 42;
    });
    snapshot(iris, "sleeves", [](const Surface &s) { return s.order == 50 || s.order == 51; });
    snapshot(model, "top", [](const Surface &s) { return s.id == "top"; });
    snapshot(tank, "tank", [](const Surface &s) { return s.id == "tank"; });
    for (bool wearing : {false,true}) {
        auto view = model;
        view.layers.clear();
        for(auto &piece:headset)
            if (wearing ? piece.id.startsWith("worn") || piece.id == "band" : piece.id.startsWith("neck"))
                view.layers.push_back(piece);
        snapshot(view,wearing ? "listening" : "headphones", [](const Surface &) { return true; });
    }
    QFile file(out + "/RigData.js");
    if (!file.open(QIODevice::WriteOnly))
        throw std::runtime_error("Ошибка записи данных");
    QTextStream js(&file);
    js << ".pragma library\n// Generated by tools/naomi-2d/modular/src/pack.cpp\n";
    js << "const seconds = " << model.d.seconds << "\nconst frames = " << count
       << "\nconst steps = " << eyelidSteps << "\nconst rows = " << rows << "\nconst stride = " << stride
       << "\n";
    js << "const blinks = "
       << QJsonDocument(readJson(root + "/idle.json")["blinks"].toArray()).toJson(QJsonDocument::Compact)
       << "\n";
    js << "const parts = [\n";
    for (auto p : parts)
        js << "    " << QJsonDocument(p.toObject()).toJson(QJsonDocument::Compact) << ",\n";
    js << "]\n";
    js.flush();
    if (js.status() != QTextStream::Ok)
        throw std::runtime_error("Неполная таблица слоёв");
    std::cout << tiles.size() << " layers, " << vertices << " vertices, " << count << " keys\n";
}
} // namespace
int main(int argc, char **argv) {
    if (argc != 3 || !QDir().mkpath(argv[2]))
        return 2;
    try {
        build(argv[1], argv[2]);
    } catch (std::exception &e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
