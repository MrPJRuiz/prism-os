#!/bin/bash
# Instrument only the test executable in a disposable debhelper build tree.
set -euo pipefail
cd "${1:?built prismos-welcome source}"
test -e obj-x86_64-linux-gnu/prismos-welcome
cp src/main.cpp src/main.cpp.orig
cp qml/setup/AccountStep.qml account.orig
trap 'mv src/main.cpp.orig src/main.cpp; mv account.orig qml/setup/AccountStep.qml' EXIT
sed -i '/id: page$/a\    property alias testName: nameField.text\n    property alias testHost: computerField.text' qml/setup/AccountStep.qml
sed -i '1i#include <QQmlExpression>\n#include <QQmlContext>\n#include <QTimer>' src/main.cpp
cat >test-account.inc <<'EOF'
    QTimer::singleShot(250, &app, [&]() {
        auto *root = engine.rootObjects().value(0);
        if (!root) qFatal("Missing window");
        QQmlExpression test(qmlContext(root), root, QStringLiteral(R"JS(
            (function() {
                const account = stepLoader.item;
                if (!account || !account.visible || !account.enabled || root.step !== 3) return false;
                root.back();
                if (account.visible || account.enabled) return false;
                root.next();
                return stepLoader.item === account && account.visible;
            })()
        )JS"));
        if (!test.evaluate().toBool()) qFatal("Back to region/Wi-Fi failed");
        QQmlExpression fields(qmlContext(root), root, QStringLiteral("stepLoader.item"));
        auto *account = fields.evaluate().value<QObject *>();
        if (!account || !account->setProperty("testName", QStringLiteral("Test User"))
            || !account->setProperty("testHost", QStringLiteral("custom-pc"))) qFatal("Cannot enter account details");
        for (int i=0; i<3; ++i) {
            QMetaObject::invokeMethod(root, "next");
            if (root->property("step").toInt()!=4) qFatal("Next failed");
            QMetaObject::invokeMethod(root, "back");
            if (fields.evaluate().value<QObject *>() != account) qFatal("Account lost");
            if (!account->property("visible").toBool() || !account->property("enabled").toBool()
                || account->property("testName").toString() != "Test User"
                || account->property("testHost").toString() != "custom-pc") qFatal("Account fields lost");
        }
        qInfo("PASS name and custom hostname after three navigation cycles");
        app.exit(0);
    });
EOF
sed -i '/engine.loadFromModule/r test-account.inc' src/main.cpp
cmake --build obj-x86_64-linux-gnu --target prismos-welcome -j4
cp obj-x86_64-linux-gnu/prismos-welcome "${2:?test executable destination}"
