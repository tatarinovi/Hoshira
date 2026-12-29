// Покадровый контроль на том же риге, что и рабочая модель.
// stdout зарезервирован для потока RGBA, диагностика идёт в stderr.
#include "rig.h"
#include <cstdio>
#include <cstring>

namespace {
using namespace naomi;
constexpr int fps = 30, duration = 8, headRows = 234;
constexpr double still = .63;

void require(bool ok, const char *message) {
    if (!ok)
        throw std::runtime_error(message);
}

Control demo(double t) {
    Control c;
    c.flex = smooth(1.6, 3.25, t) * smooth(5.95, 4.35, t);
    return c;
}

// Проверяем силуэт на выход за рамку и покрытие костей по всей длине.
// Выбираем точки в исходном пространстве и деформируем вместе с сеткой.
void contour(const QImage &frame, const Pose &pose) {
    for (int y = 0; y < frame.height(); ++y) {
        auto row = reinterpret_cast<const QRgb *>(frame.constScanLine(y));
        require(!row[0] && !row[frame.width() - 1], "Касание боковой границы");
        if (y == 0 || y == frame.height() - 1)
            require(std::all_of(row, row + frame.width(), [](QRgb c) { return !c; }),
                    "Касание верхней или нижней границы");
    }
    auto cover = [&](Skin skin, Point a, Point b) {
        int n = int(std::ceil(std::hypot(b.x - a.x, b.y - a.y)));
        for (int i = 0; i <= n; ++i) {
            auto uv = mix(a, b, double(i) / n);
            QPoint at = (pose.at(skin, uv) + margin).qt().toPoint();
            if (qAlpha(frame.pixel(at)) < 240)
                throw std::runtime_error("Просвет на кости в " + std::to_string(at.x()) + "," +
                                         std::to_string(at.y()));
        }
    };
    auto joint = [&](const QString &name) { return pose.d.joint(name); };
    cover(Skin::Head, joint("crown"), joint("head"));
    cover(Skin::Head, joint("eye_l"), joint("eye_r"));
    cover(Skin::Body, joint("head"), joint("pelvis"));
    for (auto arm : {Skin::ArmL, Skin::ArmR}) {
        QString suffix = arm == Skin::ArmL ? "_l" : "_r";
        auto shoulder = joint("shoulder" + suffix);
        auto elbow = joint("elbow" + suffix);
        auto wrist = joint("wrist" + suffix);
        auto hip = joint("hip" + suffix);
        auto knee = joint("knee" + suffix);
        auto ankle = joint("ankle" + suffix);
        cover(Skin::Head, joint("crown"), joint("ear" + suffix));
        cover(Skin::Body, joint("chest"), shoulder);
        cover(arm, shoulder, elbow);
        cover(Skin::Body, joint("pelvis"), hip);
        // У плеча, предплечья и кисти разные сетки. Проверяем полосу
        // вокруг шва по центру и по обе стороны от оси кости.
        auto axis = wrist - elbow;
        axis = axis * (1. / std::hypot(axis.x, axis.y));
        Point normal{-axis.y, axis.x};
        for (double offset : {-7., 0., 7.}) {
            Point shift = normal * offset;
            cover(arm, elbow + shift - axis * 5., wrist + shift + axis * 18.);
            // Захватываем также границу голени и стопы ниже щиколотки.
            Point dx{offset, 0.};
            cover(Skin::Body, hip + dx, knee + dx);
            cover(Skin::Body, knee + dx, ankle + dx);
            cover(Skin::Body, ankle + dx, ankle + dx + Point{0., 42.});
        }
    }
}

void checkSleeves(const Rig &rig) {
    std::map<QString, int> order;
    for (const auto &layer : rig.layers) {
        require(layer.mask.isNull(), "Для «Ирис» не предусмотрено перекрашивание");
        order.emplace(layer.id, layer.order);
    }
    require(!order.contains("top") && !order.contains("tank"), "Лишний верх в комплекте «Ирис»");
    for (QString side : {"_l", "_r"}) {
        int back = order.at("sleeve_back" + side), front = order.at("sleeve" + side);
        require(back > order.at("haori" + side) && back > order.at("skirt"),
                "Подкладка рукава скрылась за одеждой");
        for (int skin : {order.at("lower" + side), order.at("hand" + side)})
            require(back < skin && skin < front, "Кисть и предплечье должны проходить внутри рукава");
    }
}

void checkIris(const QImage &body, const QImage &dressed, const Pose &pose) {
    // У «Ирис» высокий воротник. Граница сверки проходит чуть ниже подбородка.
    auto chin = pose.at(Skin::Head, {320., 201.}) + margin;
    require(!std::memcmp(body.constBits(), dressed.constBits(), size_t(body.bytesPerLine()) * qCeil(chin.y)),
            "Комплект «Ирис» изменил портрет");
    for (auto arm : {Skin::ArmL, Skin::ArmR}) {
        const auto &bone = pose.arms[arm == Skin::ArmR];
        auto axis = bone.wrist - bone.elbow;
        auto palm = bone.wrist + axis * (24. / std::hypot(axis.x, axis.y));
        auto at = (pose.at(arm, palm) + margin).qt().toPoint();
        QRect center(at.x() - 3, at.y() - 3, 7, 7);
        require(body.copy(center) == dressed.copy(center), "Рукав закрывает ладонь");
    }
    // За пределами V-образного выреза и выше манжет «Ирис» закрывает
    // плечи и торс. Отделяем тёплую кожу от сиреневой ткани и вышивки.
    for (int y = 220; y <= 466; ++y) {
        auto skin = reinterpret_cast<const QRgb *>(body.constScanLine(y + int(margin.y))) + int(margin.x);
        auto cloth = reinterpret_cast<const QRgb *>(dressed.constScanLine(y + int(margin.y))) + int(margin.x);
        for (int x = 132; x <= 507; ++x) {
            if (y < 290 && std::abs(x - 319) < 50)
                continue;
            if (qRed(skin[x]) > 165 && qRed(cloth[x]) > 159 && qRed(cloth[x]) - qBlue(cloth[x]) > 28)
                throw std::runtime_error("Просвет кожи под рукавом «Ирис» в " + std::to_string(x) + "," +
                                         std::to_string(y));
        }
    }
}

// Закрепление стоп проверяется побайтно ещё до окраски шнурков.
QImage feet(const QImage &frame) {
    constexpr int y = 910;
    return frame.copy(0, y, frame.width(), frame.height() - y);
}

void checkTint(const QImage &original, const QImage &dyed, bool full = true) {
    int changed = 0;
    for (int y = 0; y < original.height(); ++y) {
        auto a = reinterpret_cast<const QRgb *>(original.constScanLine(y));
        auto b = reinterpret_cast<const QRgb *>(dyed.constScanLine(y));
        for (int x = 0; x < original.width(); ++x) {
            if (a[x] == b[x])
                continue;
            require(y >= headRows, "Акцент попал на область головы");
            require(qAlpha(a[x]) == qAlpha(b[x]), "Акцент изменил прозрачность");
            ++changed;
        }
    }
    if (full)
        require(changed > 0, "Акцент не изменил ни одного пикселя");
}

struct Proof {
    QString name;
    Rig rig;
    double smallest = 1.;
    QImage fixedFeet;

    Proof(QString label, Rig model) : name(std::move(label)), rig(std::move(model)) {
        require(rig.d.fps == fps && rig.d.seconds == duration, "Ожидается 8 секунд по 30 кадров");
        auto start = rig.draw(0, {});
        require(start == rig.draw(duration, {}), "Начало и конец цикла различаются");
        fixedFeet = feet(start);
    }

    QImage draw(double t, Control c = {}) {
        auto frame = rig.draw(t, c, false, &smallest);
        contour(frame, Pose(rig.d, t, c));
        require(feet(frame) == fixedFeet, "Стопы сдвинулись");
        return frame;
    }

    QImage idle(double t) {
        auto frame = draw(t);
        if (name == "top" || name == "tank") {
            Control tint;
            tint.tint = 1;
            checkTint(frame, rig.draw(t, tint));
        }
        return frame;
    }

    QImage demonstrate(double t, QImage frame) {
        auto c = demo(t);
        if (c.flex > 0) {
            Control arm;
            arm.flex = c.flex;
            frame = draw(t, arm);
        }
        return frame;
    }

    void bend(double t) {
        Control c;
        c.flex = 1;
        const auto wrist = rig.d.joint("wrist_r");
        auto start = Pose(rig.d, t, {}).at(Skin::ArmR, wrist);
        auto end = Pose(rig.d, t, c).at(Skin::ArmR, wrist);
        require(start.y - end.y > 90, "Правая на экране рука не поднялась");
        draw(t, c);
    }
};

// Обе панели показывают исходные пиксели рендера в масштабе 1:1.
QImage backdrop() {
    int width = frameSize.width(), height = frameSize.height();
    QImage out(2 * width, height, QImage::Format_RGBA8888);
    QPainter p(&out);
    for (int side : {0, 1}) {
        double x = (side + .5) * width;
        QRadialGradient sky(x, 454, 818);
        sky.setColorAt(0, QColor(side ? "#fcfaff" : "#3b364d"));
        sky.setColorAt(1, QColor(side ? "#deddeb" : "#171621"));
        p.fillRect(side * width, 0, width, height, sky);
        p.save();
        p.translate(x, 1062);
        p.scale(1., .1);
        QRadialGradient shadow(0, 0, 158);
        shadow.setColorAt(0, QColor(25, 16, 37, side ? 58 : 160));
        shadow.setColorAt(1, QColor(25, 16, 37, 0));
        p.fillRect(-158, -158, 316, 316, shadow);
        p.restore();
    }
    p.end();
    return out;
}

void videoFrame(const QImage &top, const QImage &tank) {
    static const QImage background = backdrop();
    QImage out = background;
    QPainter p(&out);
    p.drawImage(0, 0, top);
    p.drawImage(top.width(), 0, tank);
    p.end();
    auto bytes = size_t(out.sizeInBytes());
    require(std::fwrite(out.constBits(), 1, bytes, stdout) == bytes, "Ошибка записи кадра");
}
} // namespace

int main(int argc, char **argv) {
    if (argc != 4)
        return 2;
    bool video = !std::strcmp(argv[3], "--video");
    if (!video && std::strcmp(argv[3], "--check"))
        return 2;
    int index = 0;
    try {
        const QString root = argv[1], dir = argv[2];
        Proof base("base", Rig(root, "")), top("top", Rig(root, "cargo", "top")),
            tank("tank", Rig(root, "cargo", "tank")), iris("iris", Rig(root, "iris"));
        checkSleeves(iris.rig);
        Control bind{0, 0}, flex;
        flex.flex = 1;
        auto bare = Rig(root, "", "", Hands::Open).draw(0, bind);
        save(bare, dir + "/bind.png");
        save(bare.copy(QRect(margin.qt().toPoint(), canvas)), dir + "/bind-canvas.png");
        save(Rig(root, "cargo", "top", Hands::Open).draw(0, bind), dir + "/dressed.png");
        save(base.draw(still), dir + "/base-idle.png");
        save(top.rig.draw(still, flex, true), dir + "/wire.png");
        save(top.draw(still, flex), dir + "/bend.png");
        save(top.draw(still), dir + "/idle.png");
        save(tank.draw(still), dir + "/tank.png");
        save(iris.draw(still), dir + "/iris.png");
        save(iris.rig.draw(still, {}, true), dir + "/iris-wire.png");
        save(tank.demonstrate(4., tank.idle(4.)), dir + "/tank-bend.png");
        for (auto model : {&base, &top, &tank})
            model->bend(still);

        for (; index < fps * duration; ++index) {
            double t = double(index) / fps;
            auto body = base.idle(t);
            auto left = top.idle(t);
            auto right = tank.idle(t);
            auto kimono = iris.idle(t);
            checkIris(body, kimono, Pose(iris.rig.d, t, {}));
            // Ниже 228-й строки к шее у одетой модели подходит шнурок кулона.
            const auto stride = size_t(body.bytesPerLine());
            require(!std::memcmp(body.constBits(), left.constBits(), stride * 229) &&
                        !std::memcmp(left.constBits(), right.constBits(), stride * headRows),
                    "Смена одежды изменила портрет");
            require(left != right, "Топ и майка совпали");
            right = tank.demonstrate(t, right);
            if (video)
                videoFrame(left, right);
        }
        if (video)
            require(std::fflush(stdout) == 0, "Ошибка вывода последнего кадра");
        for (auto model : {&base, &top, &tank, &iris})
            std::cerr << model->name.toStdString() << " · " << model->rig.faces << " треугольников, "
                      << index << " кадров, минимальное отношение площадей " << model->smallest << '\n';
        return 0;
    } catch (const std::exception &e) {
        std::cerr << "Кадр " << index << " · " << e.what() << '\n';
        return 1;
    }
}
