import QtQuick

QtObject {
    required property PhoneLink phone
    Component.onCompleted: phone.acquire()
    Component.onDestruction: if (phone) phone.release()
}
