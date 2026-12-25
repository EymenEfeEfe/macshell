import QtQuick
import Quickshell
import Quickshell.Services.Pam

// Checks the password with PAM. accepted() is emitted for PamResult.Success and nothing else.
Scope {
    id: root
    // The screen is locked for sure.
    property bool active: false
    readonly property bool busy: pam.active
    property string message: ""
    property string note: ""
    property string pending: ""
    signal failed()
    signal accepted()

    function submit(text: string): void {
        if (!active || busy || text === "")
            return;
        clear.stop();
        message = "";
        note = "";
        pending = text;
        if (!pam.start())
            refuse("Parola denetlenemiyor");
    }
    function refuse(why: string): void {
        pending = "";
        message = why;
        clear.restart();
        failed();
    }
    onActiveChanged: {
        pam.abort();
        pending = "";
        message = "";
        note = "";
    }
    Timer {
        id: clear
        interval: 6000
        onTriggered: root.message = ""
    }
    PamContext {
        id: pam
        configDirectory: Quickshell.shellPath("kilit/pam")
        config: "parola"
        onPamMessage: {
            if (responseRequired) {
                const answer = root.pending;
                root.pending = "";
                respond(answer);
            } else if (message) {
                root.note = message; // such as the notice that the account is blocked for some minutes
            }
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.pending = "";
                root.accepted();
            } else if (result === PamResult.Failed) {
                root.refuse(root.note || "Parola yanlış");
            } else if (result === PamResult.MaxTries) {
                root.refuse(root.note || "Çok fazla deneme, biraz bekle");
            } else {
                root.refuse(root.note || "Parola denetlenemedi");
            }
        }
    }
}
