import QtQuick
import QtTest
TestCase {
    name: "Encryption"
    width: 820; height: 800; visible: true
    when: windowShown
    QtObject {
        id: installerStub
        property bool encryptionReady
        property string recoveryKey: "test"
        function obscure(s) { return "mock" + s }
    }
    QtObject {
        id: globalStub
        property var state: ({})
        function insert(key, value) {state[key]=value}
    }
    Rectangle { anchors.fill: parent; color: "#13192a" }
    Encryption { id: page; anchors.fill: parent }
    function test_modes() {
        page.onActivate()
        wait(120)
        grabImage(page).save("/tmp/encryption-default.png")
        compare(globalStub.state.prismosEncrypt,false)
        compare(globalStub.state.prismosRecovery,false)
        verify(installerStub.encryptionReady)
        mouseClick(findChild(page, "diskOption1"))
        compare(page.dontEncrypt,false)
        wait(120)
        grabImage(page).save("/tmp/encryption-enabled.png")
        verify(!installerStub.encryptionReady)
        page.passInput = "long enough"
        page.confirmInput = "wrong"
        verify(!installerStub.encryptionReady)
        page.confirmInput = "long enough"
        verify(installerStub.encryptionReady)
        compare(globalStub.state.prismosEncrypt,true)
        compare(globalStub.state.prismosRecovery,true)
        mouseClick(findChild(page, "diskOption0"))
        compare(page.dontEncrypt,true)
        page.onLeave()
        compare(globalStub.state.prismosDiskPassword,"")
        compare(globalStub.state.prismosRecoveryKey,"")
    }
}
