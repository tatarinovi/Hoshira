#include "motion.h"
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QCryptographicHash>
#include <QTextStream>

using namespace mist;

namespace {
QByteArray readFile(const QString &path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) throw std::runtime_error(path.toStdString());
    return f.readAll();
}

QImage readImage(const QString &path) {
    QImage im(path);
    if (im.size()!=QSize(Rig::width,Rig::height))
        throw std::runtime_error(("Неверный холст " + path).toStdString());
    return im;
}

void save(const QImage &im, const QString &path) {
    if (!im.save(path)) throw std::runtime_error(("Ошибка записи " + path).toStdString());
}

struct Surface {
    Part id;
    Mesh mesh;
    Surface(Part part, const QImage &canvas, QRect r, int step):id(part),mesh(canvas,r,step) {}

    std::vector<Point> deform(const Pose &pose) const {
        std::vector<Point> points;
        points.reserve(mesh.uv.size());
        for (auto v:mesh.uv) {
            auto p=pose.vertex(id,v);
            if (!(p.x>=0 && p.x<Rig::width && p.y>=0 && p.y<Rig::height))
                throw std::runtime_error("Вершина оказалась за пределами холста");
            points.push_back(p);
        }
        return points;
    }
};
}

struct Rig::Data {
    Setup setup;
    std::vector<Surface> surfaces;
    QImage half, shut, bind;
    std::unique_ptr<Mesh> eyes;
    QString source;
    explicit Data(const QString &dir, const QJsonObject &spec)
        : setup(spec), bind(clearImage({width,height})),source(dir) {
        auto meta=QJsonDocument::fromJson(readFile(dir+"/layers.json")).object();
        auto list=meta["layers"].toArray();
        auto sha=QCryptographicHash::hash(readFile(dir+"/base.png"),QCryptographicHash::Sha256);
        if (list.size()!=33 || meta["order"]!="back-to-front" || meta["pose"]!="sitting"
            || meta["inputSha256"].toString().toLatin1()!=sha.toHex())
            throw std::runtime_error("Нужны утверждённые слои Sitting этапа 4");
        half=readImage(dir+"/eyes-half.png").convertToFormat(format);
        shut=readImage(dir+"/eyes-closed.png").convertToFormat(format);
        // Два узких края, попавшие в маску косы, следуют за телом.
        // Перераспределяем их только в текстурах в памяти.
        auto braid=readImage(dir+"/layers/31_Braid.png").convertToFormat(format);
        auto trim=clearImage(bind.size());
        for (int y=502;y<697;++y) for (int x=524;x<670;++x) {
            if ((y>=641 && x>=631) || (y>=512 && x<541) || (y>=674 && x>608)) {
                trim.setPixel(x,y,braid.pixel(x,y));
                braid.setPixel(x,y,0);
            }
        }
        int n=0;
        for (auto item:spec["surfaces"].toArray()) {
            auto group=item.toArray();
            if (group.size()<3 || group[1].toInt()<3 || group[1].toInt()>48)
                throw std::runtime_error("Неверная сетка");
            auto id=names.indexOf(group[0].toString());
            if (id<0) throw std::runtime_error("Неизвестная поверхность");
            QImage canvas=clearImage(bind.size());
            QRect bounds;
            for (int j=2;j<group.size();++j) {
                if (n>=list.size()) throw std::runtime_error("Лишний слой");
                auto record=list[n].toObject();
                auto box=record["bounds"].toArray();
                if (record["name"]!=group[j] || n!=record["index"].toInt(-1) || box.size()!=4)
                    throw std::runtime_error("Нарушен порядок слоёв");
                QRect r(box[0].toInt(),box[1].toInt(),box[2].toInt()-box[0].toInt(),
                        box[3].toInt()-box[1].toInt());
                QImage layer=readImage(dir+"/"+record["file"].toString());
                if (r.isEmpty() || !layer.rect().contains(r) || !layer.hasAlphaChannel())
                    throw std::runtime_error("Неверные границы или прозрачность слоя");
                if (record["name"]=="Braid") layer=braid;
                if (record["name"]=="UpperArm_R" || record["name"]=="Torso") {
                    QRect patch=record["name"]=="Torso"?QRect(524,502,102,200):QRect(631,640,40,58);
                    QPainter(&layer).drawImage(patch,trim,patch);
                }
                // Подложка #cececf в просветах между прядями и под руками.
                // Не трогаем цвет линий, подавляем остаточный холодный ореол.
                for (int y=r.top();y<=r.bottom();++y) for (int x=r.left();x<=r.right();++x) {
                    auto c=layer.pixel(x,y);
                    if (c==0xffcececf || (qAlpha(c)>0 && qAlpha(c)<67
                         && qBlue(c)>qRed(c)+4 && y<1030))
                        layer.setPixel(x,y,0);
                }
                QPainter(&bind).drawImage(r,layer,r);
                QPainter(&canvas).drawImage(r,layer,r);
                bounds|=r;
                ++n;
            }
            surfaces.emplace_back(Part(id),canvas,bounds,group[1].toInt());
        }
        if (n!=list.size()) throw std::runtime_error("Есть непривязанные слои");
        eyes=std::make_unique<Mesh>(bind,QRect(440,218,162,54),4);
        protectJoints();
    }

    // Двух- и трёхпиксельный припуск под непрозрачной соседней деталью.
    // Та же UV-сетка несёт скрытый край и его собственный цвет.
    void protectJoints() {
        QImage cover=clearImage(bind.size());
        for (auto it=surfaces.rbegin();it!=surfaces.rend();++it) {
            auto &m=it->mesh;
            auto &tex=m.texture;
            QRect patch;
            switch (it->id) {
            case Part::HairBack: patch=QRect(440,298,222,102); break;
            case Part::Neck: patch=QRect(442,300,150,128); break;
            case Part::Support: patch=QRect(345,401,76,237); break;
            case Part::UpperArm: patch=QRect(611,404,76,303); break;
            case Part::Braid: patch=QRect(523,350,158,99); break;
            case Part::Torso: patch=QRect(500,350,165,146); break;
            default: break;
            }
            if (!patch.isEmpty()) {
                patch=patch.translated(-m.origin).intersected(tex.rect());
                for (int step=0;step<3;++step) {
                    const QImage previous=tex;
                    for (int y=patch.top();y<=patch.bottom();++y) {
                        for (int x=patch.left();x<=patch.right();++x) {
                            if (qAlpha(previous.pixel(x,y))==255 ||
                                qAlpha(cover.pixel(m.origin+QPoint(x,y)))<255) continue;
                            for (auto d:{QPoint(0,-1), QPoint(-1,0), QPoint(0,1), QPoint(1,0)}) {
                                QPoint q=QPoint(x,y)+d;
                                if (previous.valid(q) && qAlpha(previous.pixel(q))==255) {
                                    tex.setPixel(x,y,previous.pixel(q));
                                    break;
                                }
                            }
                        }
                    }
                }
            }
            QPainter(&cover).drawImage(m.origin,tex);
        }
    }

    // Две локальные формы век Sitting. У каждой фазы совпадает положение
    // верхнего ресничного края, радужка остаётся на месте под веком.
    void lids(QImage &out, const Pose &pose) const {
        auto origin=eyes->origin;
        auto art=clearImage(eyes->texture.size());
        double amount=pose.eyelid;
        const double key=.52;
        bool closing=amount>key;
        double u=closing?(amount-key)/(1-key):amount/key;
        for (int side:{-1,1}) {
            double cx=side<0?478.5:559.;
            for (int x=int(cx)-34;x<=int(cx)+34;++x) {
                double d=(x-cx)/24;
                double round=std::max(0.,1-d*d);
                double outer=-side*d;
                double openLine=247-8.6*round+1.6*outer;
                double halfLine=249-2*round+.8*outer;
                double closedLine=252+5.25*round+.45*outer;
                double y0=closing?halfLine:openLine;
                double y1=closing?closedLine:halfLine;
                double line=y0+(y1-y0)*u;
                for (int y=222;y<=266;++y) {
                    int ax=x-origin.x(), ay=y-origin.y();
                    auto &p=reinterpret_cast<QRgb *>(art.scanLine(ay))[ax];
                    if (qAlpha(bind.pixel(x,y))<255) continue;
                    double w=smooth(222,229,y)*smooth(266,260,y)*smooth(34,26,std::abs(x-cx));
                    if (!w) continue;
                    // Симметричное совмещение двух текстур вокруг линии века.
                    double edge=std::exp(-std::pow((y-line)/6.7,2))*smooth(1.13,.77,std::abs(d));
                    double v0=y+(y0-line)*edge, v1=y+(y1-line)*edge;
                    auto a=closing?sample(half,x,v0):sample(bind,x,v0);
                    auto b=sample(closing?shut:half,x,v1);
                    double t=u*u*(3-2*u);
                    auto c=interpolate(a,b,unsigned(256*t+.5));
                    double start=closing?1.:smooth(0,.52,u);
                    p=interpolate(0,c,unsigned(256*w*start+.5));
                }
            }
        }
        std::vector<Point> pts;
        for (auto v:eyes->uv) pts.push_back(pose.skull(v,Part::Portrait));
        eyes->paint(out,art,pts);
    }
};

Rig::Rig(const QString &dir)
    :data(std::make_shared<Data>(dir,QJsonDocument::fromJson(
        readFile(dir+"/rig/sitting.json")).object())) {}

QImage Rig::draw(double time, const Controls &controls, bool wire) const {
    Pose pose(data->setup,time,controls);
    QImage out=clearImage({width,height});
    for (auto &surface:data->surfaces) {
        const auto &m=surface.mesh;
        auto vertices=surface.deform(pose);
        m.paint(out,m.texture,vertices);
        if (surface.id==Part::Bang && pose.eyelid>0)
            data->lids(out,pose);
        if (wire) {
            QPainter p(&out);
            p.setRenderHint(QPainter::Antialiasing);
            p.setPen(QPen(QColor(48,225,199,124),.65));
            m.wire(p,vertices);
        }
    }
    if (wire) {
        QPainter p(&out);
        p.setRenderHint(QPainter::Antialiasing);
        const auto &s=data->setup;
        p.setBrush(QColor(255,209,111)); p.setPen(QPen(QColor(25,41,57),1.5));
        for (Point pt:{s.waist,pose.chest(s.neck),pose.skull(s.head,Part::Portrait),
                      pose.braid(s.ribbon),s.knee,pose.vertex(Part::NearLeg,s.ankle)})
            p.drawEllipse(pt.qt(),5,5);
    }
    return out;
}

void Rig::check(const QString &out) const {
    QTextStream log(stdout);
    auto rest=draw(0,{0,0,0,0,0});
    save(rest,out+"/rest.png");
    int delta=0, changed=0;
    for (int y=0;y<height;y++) for (int x=0;x<width;x++) {
        QRgb a=data->bind.pixel(x,y), b=rest.pixel(x,y);
        if (a!=b) ++changed;
        for (int c:{0,8,16,24})
            delta=std::max(delta,std::abs(int((a>>c)&255)-int((b>>c)&255)));
    }
    log<<"rest: changed="<<changed<<" max="<<delta<<Qt::endl;
    if (delta>3) throw std::runtime_error("Сборка сеток не совпадает с исходными слоями");
    auto base=readImage(data->source+"/base.png");
    QImage pair(2*width,height,format);
    pair.fill(qRgb(206,206,207));
    QPainter(&pair).drawImage(0,0,base);
    QPainter(&pair).drawImage(width,0,rest);
    save(pair,out+"/bind.png");
    auto face=clearImage({720,360});
    for (int j=0;j<2;++j) QPainter(&face).drawImage(360*j,0,pair,337+width*j,50,360,360);
    save(face.scaledToWidth(1440,Qt::SmoothTransformation),out+"/bind-face.png");
    save(pair.scaledToHeight(860,Qt::SmoothTransformation),out+"/bind-full.png");
    if (draw(0,{})!=draw(seconds,{})) throw std::runtime_error("Не замкнут период движения");
    // Собираем только внутренние точки на стыках. Отступ нужен, чтобы
    // не считать промежутки между прядями разрывами маски.
    struct Joint {
        const char *name;
        QRect rect;
        Part anchor;
        int inset;
        std::vector<Point> probes{};
        int worst=255, hits=0;
        QPoint worstAt{};
    };
    using enum Part;
    std::vector<Joint> joints{
        {"neck",{432,301,143,125}, Neck,10},
        {"shoulders",{324,416,374,170}, Torso,4},
        {"ribbon",{560,359,82,69}, Bow,6},
        {"hair",{419,131,186,159}, Portrait,6},
        {"braid",{535,424,96,238}, Torso,9},
        {"skirt",{332,725,361,186}, Skirt,4},
        {"knees",{353,896,341,183}, Skirt,3}
    };
    int triangleCount=0;
    for (auto &surface:data->surfaces) triangleCount+=int(surface.mesh.triangles.size());
    log<<"meshes="<<data->surfaces.size()<<" triangles="<<triangleCount<<Qt::endl;
    for (auto &j:joints) {
        for (int y=j.rect.top();y<=j.rect.bottom();++y) for (int x=j.rect.left();x<=j.rect.right();++x) {
            bool interior=true;
            for (int b=-j.inset;b<=j.inset&&interior;++b) {
                auto p=reinterpret_cast<const QRgb*>(rest.constScanLine(y+b));
                for (int a=-j.inset;a<=j.inset;++a) if (qAlpha(p[x+a])<253) {
                    interior=false;
                    break;
                }
            }
            if (interior) j.probes.push_back({double(x),double(y)});
        }
    }
    double minArea=2, maxArea=0;
    QImage heat=clearImage(rest.size());
    heat.fill(qRgb(17,24,34));
    QPainter(&heat).drawImage(0,0,rest);
    for (int n=0;n<fps*seconds;++n) {
        double time=double(n)/fps;
        Pose pose(data->setup,time,{});
        QImage current=draw(time,{});
        for (auto &surface:data->surfaces) {
            auto pts=surface.deform(pose);
            for (auto [a,b,c]:surface.mesh.triangles) {
                auto &uv=surface.mesh.uv;
                double ratio=cross(pts[b]-pts[a],pts[c]-pts[a])/cross(uv[b]-uv[a],uv[c]-uv[a]);
                minArea=std::min(minArea,ratio);
                maxArea=std::max(maxArea,ratio);
            }
        }
        for (auto &j:joints) for (auto p:j.probes) {
            auto q=j.anchor==Bow ? pose.chest(p) : pose.vertex(j.anchor,p);
            int alpha=qAlpha(current.pixel(qRound(q.x),qRound(q.y)));
            if (alpha<j.worst) { j.worst=alpha; j.worstAt=p.qt().toPoint(); }
            if (alpha<248) {
                j.hits++;
                heat.setPixel(int(p.x),int(p.y),qRgb(255,0,0));
            }
        }
    }
    log<<"area ratio: "<<minArea<<".."<<maxArea<<Qt::endl;
    bool ok=minArea>.45 && maxArea<1.6;
    for (auto &j:joints) {
        log<<j.name<<" probes="<<j.probes.size()<<" min alpha="<<j.worst<<" at "
           <<j.worstAt.x()<<","<<j.worstAt.y()<<" samples <248="<<j.hits<<Qt::endl;
        ok=ok&&!j.probes.empty()&&j.hits==0;
    }
    save(heat,out+"/seams.png");
    if (!ok) throw std::runtime_error("Проверь стыки в seams.png и площади треугольников");

}
