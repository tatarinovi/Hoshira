#include "rig.h"
#include <QDir>
#include <QTextStream>

int main(int argc, char **argv) {
    try {
        if (argc<3) throw std::runtime_error("Используй run из каталога рига");
        const QString mode=argv[2];
        Rig rig(argv[1]);
        if (mode=="view") return showViewer(argc,argv,rig);
        if (argc<4) throw std::runtime_error("Требуется каталог вывода");
        QDir out(argv[3]);
        if (!out.mkpath(".")) throw std::runtime_error("Не удалось создать каталог");
        if (mode=="check") {
            rig.check(out.absolutePath());
        } else if (mode=="render" || mode=="wire") {
            auto frame=[&](int n) {
                if (n<0 || n>Rig::fps*Rig::seconds) throw std::runtime_error("Неверный номер кадра");
                auto path=out.filePath(QString("%1.png").arg(n,3,10,QChar('0')));
                auto image=rig.draw(double(n)/Rig::fps,{},mode=="wire");
                if (!image.save(path)) throw std::runtime_error("Ошибка записи PNG");
            };
            if (argc==4) {
                for (int n=0;n<Rig::seconds*Rig::fps;++n) frame(n);
            } else {
                for (int a=4;a<argc;++a) {
                    bool ok;
                    int n=QString(argv[a]).toInt(&ok);
                    if (!ok) throw std::runtime_error("Ожидается номер кадра");
                    frame(n);
                }
            }
        } else throw std::runtime_error("Доступны view, check, render и wire");
        return 0;
    } catch (const std::exception &e) {
        QTextStream(stderr)<<e.what()<<Qt::endl;
        return 1;
    }
}
