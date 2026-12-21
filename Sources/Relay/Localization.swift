import Foundation

/// Interface language, taken from the system language (Settings › General › Language & Region).
enum Lang: String {
    case en, fr, es, de, ja

    static let current: Lang = {
        for identifier in Locale.preferredLanguages {
            let code = Locale(identifier: identifier).language.languageCode?.identifier
                ?? String(identifier.prefix(2))
            if let lang = Lang(rawValue: code) { return lang }
        }
        return .en
    }()
}

func tr(_ en: String, _ fr: String, _ es: String, _ de: String, _ ja: String) -> String {
    switch Lang.current {
    case .en: return en
    case .fr: return fr
    case .es: return es
    case .de: return de
    case .ja: return ja
    }
}

/// Every interface string.
enum S {
    static var ok: String { "OK" }
    static var cancel: String { tr("Cancel", "Annuler", "Cancelar", "Abbrechen", "キャンセル") }
    static var open: String { tr("Open", "Ouvrir", "Abrir", "Öffnen", "開く") }
    static var refresh: String { tr("Refresh", "Actualiser", "Actualizar", "Aktualisieren", "更新") }
    static var settingsMenu: String { tr("Settings…", "Réglages…", "Ajustes…", "Einstellungen …", "設定…") }
    static var quit: String { tr("Quit Relay", "Quitter Relay", "Salir de Relay", "Relay beenden", "Relay を終了") }
    static var checkUpdates: String { tr("Check for Updates…", "Rechercher des mises à jour…", "Buscar actualizaciones…", "Nach Updates suchen …", "アップデートを確認…") }

    // MARK: States
    static var stateIdle: String { tr("Idle", "En attente", "Inactivo", "Untätig", "待機中") }
    static var stateWorking: String { tr("Working", "Au travail", "Trabajando", "Arbeitet", "作業中") }
    static var stateNeedsYou: String { tr("Needs you", "T'attend", "Te necesita", "Braucht dich", "要対応") }
    static var stateFinished: String { tr("Finished", "Terminé", "Terminado", "Fertig", "完了") }

    // MARK: Panel
    static var usageHeader: String { tr("Claude Code usage", "Utilisation de Claude Code", "Uso de Claude Code", "Claude-Code-Nutzung", "Claude Code の使用量") }
    static var needsYouHeader: String { tr("Needs you", "T'attend", "Te necesita", "Braucht dich", "要対応") }
    static var sessionsHeader: String { tr("Sessions", "Sessions", "Sesiones", "Sitzungen", "セッション") }
    static var left: String { tr("left", "restant", "restante", "übrig", "残り") }
    static var tokens: String { tr("tokens", "tokens", "tokens", "Tokens", "トークン") }
    static func resetsIn(_ d: String) -> String { tr("Resets in \(d)", "Remise à zéro dans \(d)", "Se reinicia en \(d)", "Zurückgesetzt in \(d)", "\(d) 後にリセット") }
    static func sessionTokens(_ n: String) -> String { tr("\(n) tokens this window", "\(n) tokens dans cette fenêtre", "\(n) tokens en esta ventana", "\(n) Tokens in diesem Fenster", "この枠で \(n) トークン") }
    static func ahead(_ p: Int) -> String { tr("\(p) % ahead of pace", "\(p) % plus vite que prévu", "\(p) % por delante del ritmo", "\(p) % über dem Tempo", "ペースより \(p)% 速い") }
    static func behind(_ p: Int) -> String { tr("\(p) % under pace", "\(p) % de marge", "\(p) % por debajo del ritmo", "\(p) % unter dem Tempo", "ペースより \(p)% 余裕") }
    static var onPace: String { tr("On pace", "Dans le rythme", "Al ritmo", "Im Tempo", "ペース通り") }
    static func limitAt(_ t: String) -> String { tr("Limit around \(t)", "Limite vers \(t)", "Límite hacia las \(t)", "Limit gegen \(t)", "\(t) 頃に上限") }
    static var noActiveWindow: String { tr("No active 5-hour window: you have the full quota.", "Aucune fenêtre de 5 h en cours : tout ton quota est disponible.", "Sin ventana de 5 h activa: tienes toda la cuota.", "Kein aktives 5-Stunden-Fenster: volles Kontingent.", "5時間枠はありません：上限まで使えます。") }
    static func today(_ n: String) -> String { tr("Today \(n)", "Aujourd'hui \(n)", "Hoy \(n)", "Heute \(n)", "今日 \(n)") }
    static func week(_ n: String) -> String { tr("7 days \(n)", "7 jours \(n)", "7 días \(n)", "7 Tage \(n)", "7日間 \(n)") }
    static var estimateNote: String { tr("* Estimated from your busiest past window. Set your own limit in Settings.",
                                         "* Estimé d'après ta fenêtre la plus chargée. Tu peux fixer ta limite dans les réglages.",
                                         "* Estimado según tu ventana más intensa. Ajusta tu límite en Ajustes.",
                                         "* Geschätzt aus deinem intensivsten Fenster. Eigenes Limit in den Einstellungen.",
                                         "* 過去で最も多い枠からの推定。設定で上限を指定できます。") }
    static var connectPrompt: String { tr("Connect Claude Code to see your sessions live and answer its questions from here.",
                                          "Connecte Claude Code pour suivre tes sessions en direct et répondre à ses questions d'ici.",
                                          "Conecta Claude Code para ver tus sesiones en directo y responder desde aquí.",
                                          "Verbinde Claude Code, um Sitzungen live zu sehen und von hier zu antworten.",
                                          "Claude Code を接続すると、セッションをライブで確認し、ここから応答できます。") }
    static var connectClaude: String { tr("Connect Claude Code", "Connecter Claude Code", "Conectar Claude Code", "Claude Code verbinden", "Claude Code を接続") }
    static var noSessions: String { tr("No session yet. Start `claude` in a terminal or in the workspace.", "Aucune session pour l'instant. Lance `claude` dans un terminal ou dans l'espace de travail.", "Aún no hay sesiones. Ejecuta `claude` en una terminal o en el espacio de trabajo.", "Noch keine Sitzung. Starte `claude` im Terminal oder im Arbeitsbereich.", "まだセッションはありません。ターミナルかワークスペースで `claude` を起動してください。") }
    static func focusMinutes(_ m: Int) -> String { tr("\(m) min focused", "\(m) min de concentration", "\(m) min de foco", "\(m) Min. fokussiert", "集中 \(m) 分") }

    // MARK: Cards
    static func wantsTo(_ tool: String) -> String { tr("Claude wants to use \(tool):", "Claude veut utiliser \(tool) :", "Claude quiere usar \(tool):", "Claude möchte \(tool) verwenden:", "Claude が \(tool) を使おうとしています：") }
    static var allow: String { tr("Allow", "Autoriser", "Permitir", "Erlauben", "許可") }
    static var allowAlways: String { tr("Always", "Toujours", "Siempre", "Immer", "常に許可") }
    static var deny: String { tr("Deny", "Refuser", "Denegar", "Ablehnen", "拒否") }
    static var answerInTerminal: String { tr("Answer in the terminal instead", "Répondre plutôt dans le terminal", "Responder en la terminal", "Stattdessen im Terminal antworten", "ターミナルで応答する") }
    static func moreWaiting(_ n: Int) -> String { tr("+\(n) more waiting", "+\(n) autres en attente", "+\(n) más en espera", "+\(n) weitere warten", "ほか \(n) 件待機中") }
    static func notifNeedsYou(_ p: String) -> String { tr("\(p) needs you", "\(p) t'attend", "\(p) te necesita", "\(p) braucht dich", "\(p) が応答を待っています") }
    static func notifFinished(_ p: String) -> String { tr("\(p) is done", "\(p) a terminé", "\(p) ha terminado", "\(p) ist fertig", "\(p) が完了しました") }

    // MARK: Breaks
    static var breakTitle: String { tr("Time for a break", "C'est l'heure d'une pause", "Hora de un descanso", "Zeit für eine Pause", "休憩の時間です") }
    static func breakBody(_ m: Int) -> String { tr("You've been at it for \(m) minutes. Stand up, stretch, look away from the screen: your agents keep working.",
                                                   "Ça fait \(m) minutes que tu enchaînes. Lève-toi, étire-toi, regarde au loin : tes agents continuent de travailler.",
                                                   "Llevas \(m) minutos. Levántate, estírate y aparta la vista: tus agentes siguen trabajando.",
                                                   "Du arbeitest seit \(m) Minuten. Steh auf, streck dich, schau weg: deine Agenten arbeiten weiter.",
                                                   "\(m) 分続けています。立ってストレッチし、画面から目を離しましょう。エージェントは作業を続けます。") }
    static var takeBreak: String { tr("Take a Break", "Faire une pause", "Descansar", "Pause machen", "休憩する") }
    static var snooze: String { tr("In 10 min", "Dans 10 min", "En 10 min", "In 10 Min.", "10分後") }
    static var skip: String { tr("Skip", "Passer", "Omitir", "Überspringen", "スキップ") }
    static var onBreak: String { tr("On a break", "En pause", "En descanso", "In der Pause", "休憩中") }
    static var onBreakBody: String { tr("Relay will tell you if an agent needs you.", "Relay te préviendra si un agent a besoin de toi.", "Relay te avisará si un agente te necesita.", "Relay meldet sich, wenn ein Agent dich braucht.", "エージェントが応答を求めたら Relay が知らせます。") }
    static var backToWork: String { tr("Back to Work", "Reprendre", "Volver al trabajo", "Weiterarbeiten", "作業に戻る") }
    static var breakOverTitle: String { tr("Break's over", "Fin de la pause", "Fin del descanso", "Pause vorbei", "休憩終了") }
    static var breakOverBody: String { tr("Welcome back.", "Bon retour.", "Bienvenido de nuevo.", "Willkommen zurück.", "おかえりなさい。") }

    // MARK: Workspace
    static var workspace: String { tr("Workspace", "Espace de travail", "Espacio de trabajo", "Arbeitsbereich", "ワークスペース") }
    static var shell: String { tr("Shell", "Terminal", "Terminal", "Shell", "シェル") }
    static func panesCount(_ n: Int) -> String { tr("\(n) agent(s)", "\(n) agent(s)", "\(n) agente(s)", "\(n) Agent(en)", "エージェント \(n)") }
    static func newPane(_ a: String) -> String { tr("New \(a) pane…", "Nouveau panneau \(a)…", "Nuevo panel \(a)…", "Neues \(a)-Fenster …", "新しい \(a) ペイン…") }
    static var chooseProject: String { tr("Choose the project folder", "Choisis le dossier du projet", "Elige la carpeta del proyecto", "Projektordner wählen", "プロジェクトのフォルダを選択") }
    static var emptyWorkspace: String { tr("Your agents, side by side", "Tes agents, côte à côte", "Tus agentes, lado a lado", "Deine Agenten, nebeneinander", "エージェントを並べて") }
    static var emptyWorkspaceBody: String { tr("Open Claude Code, Codex or a shell in any project. Each pane shows what its agent is doing and when it needs you.",
                                               "Ouvre Claude Code, Codex ou un terminal dans n'importe quel projet. Chaque panneau montre ce que fait son agent et quand il a besoin de toi.",
                                               "Abre Claude Code, Codex o una terminal en cualquier proyecto. Cada panel muestra qué hace su agente y cuándo te necesita.",
                                               "Öffne Claude Code, Codex oder eine Shell in einem Projekt. Jedes Fenster zeigt, was sein Agent tut und wann er dich braucht.",
                                               "任意のプロジェクトで Claude Code、Codex、シェルを開けます。各ペインにエージェントの状態が表示されます。") }
    static var restart: String { tr("Restart", "Relancer", "Reiniciar", "Neu starten", "再起動") }
    static var closePane: String { tr("Close and stop the agent", "Fermer et arrêter l'agent", "Cerrar y detener el agente", "Schließen und Agent beenden", "閉じてエージェントを停止") }

    // MARK: Settings
    static var settingsTitle: String { tr("Relay Settings", "Réglages de Relay", "Ajustes de Relay", "Relay-Einstellungen", "Relay の設定") }
    static var tabGeneral: String { tr("General", "Général", "General", "Allgemein", "一般") }
    static var tabUsage: String { tr("Usage", "Utilisation", "Uso", "Nutzung", "使用量") }
    static var tabAbout: String { tr("About", "À propos", "Acerca de", "Über", "情報") }
    static var launchAtLogin: String { tr("Open at login", "Ouvrir à l'ouverture de session", "Abrir al iniciar sesión", "Beim Anmelden öffnen", "ログイン時に開く") }
    static var showPercent: String { tr("Show the remaining % in the menu bar", "Afficher le % restant dans la barre de menus", "Mostrar el % restante en la barra de menús", "Verbleibende % in der Menüleiste zeigen", "残り % をメニューバーに表示") }
    static var historyHeader: String { tr("Last 30 days", "30 derniers jours", "Últimos 30 días", "Letzte 30 Tage", "過去 30 日間") }
    static var exportCSV: String { tr("Export as CSV…", "Exporter en CSV…", "Exportar como CSV…", "Als CSV exportieren …", "CSV で書き出す…") }
    static var dayLabel: String { tr("Day", "Jour", "Día", "Tag", "日") }
    static var averageLabel: String { tr("Average", "Moyenne", "Media", "Durchschnitt", "平均") }
    static func averageDay(_ v: String) -> String { tr("\(v) a day on average", "\(v) par jour en moyenne", "\(v) al día de media", "\(v) pro Tag im Schnitt", "1 日平均 \(v)") }
    static func busiestDay(_ day: String, _ v: String) -> String { tr("Busiest: \(day), \(v)", "Record : \(day), \(v)", "Máximo: \(day), \(v)", "Spitze: \(day), \(v)", "最多：\(day)、\(v)") }
    static var phoneHeader: String { tr("Phone (ntfy)", "Téléphone (ntfy)", "Teléfono (ntfy)", "Telefon (ntfy)", "スマートフォン（ntfy）") }
    static var ntfyToggle: String { tr("Notify my phone when an agent waits for me", "Prévenir mon téléphone quand un agent m'attend", "Avisar a mi teléfono cuando un agente me espera", "Mein Telefon benachrichtigen, wenn ein Agent wartet", "エージェントが待っているときスマホに通知") }
    static var ntfyServer: String { tr("Server", "Serveur", "Servidor", "Server", "サーバ") }
    static var ntfyTopic: String { tr("Topic", "Sujet", "Tema", "Thema", "トピック") }
    static var ntfyNewTopic: String { tr("New", "Nouveau", "Nuevo", "Neu", "新規") }
    static var ntfyInvalid: String { tr("Use an https:// server and a topic of letters, digits, - or _.", "Utilisez un serveur en https:// et un sujet fait de lettres, chiffres, - ou _.", "Usa un servidor https:// y un tema de letras, cifras, - o _.", "Nutze einen https://-Server und ein Thema aus Buchstaben, Ziffern, - oder _.", "https:// のサーバと、英数字・-・_ のトピックを使ってください。") }
    static var ntfyDelayLabel: String { tr("Send", "Envoyer", "Enviar", "Senden", "送信") }
    static var ntfyAtOnce: String { tr("At once", "Tout de suite", "Enseguida", "Sofort", "すぐに") }
    static func ntfyAfterMinutes(_ n: Int) -> String { tr("If still waiting after \(n) min", "S'il attend encore après \(n) min", "Si sigue esperando tras \(n) min", "Wenn nach \(n) Min. noch wartend", "\(n) 分後も待っていたら") }
    static var ntfyTest: String { tr("Send a Test", "Envoyer un test", "Enviar una prueba", "Test senden", "テスト送信") }
    static var ntfyTestMessage: String { tr("Relay can reach this phone.", "Relay peut joindre ce téléphone.", "Relay puede llegar a este teléfono.", "Relay erreicht dieses Telefon.", "Relay からこの端末に届きました。") }
    static var ntfyHelp: String { tr("Install the ntfy app on your phone and subscribe to this topic. The topic works like a password: keep it to yourself. Only the project's name is sent.", "Installez l'app ntfy sur votre téléphone et abonnez-vous à ce sujet. Le sujet sert de mot de passe : gardez-le pour vous. Seul le nom du projet est envoyé.", "Instala la app ntfy en tu teléfono y suscríbete a este tema. El tema funciona como una contraseña. Solo se envía el nombre del proyecto.", "Installiere die ntfy-App und abonniere dieses Thema. Das Thema wirkt wie ein Passwort. Nur der Projektname wird gesendet.", "スマホに ntfy アプリを入れてこのトピックを購読してください。トピックはパスワード代わりです。送るのはプロジェクト名だけです。") }
    static func ntfyTitle(_ project: String) -> String { tr("\(project) is waiting for you", "\(project) vous attend", "\(project) te espera", "\(project) wartet auf dich", "\(project) が待っています") }
    static var ntfyMessage: String { tr("Claude Code needs your answer.", "Claude Code a besoin de votre réponse.", "Claude Code necesita tu respuesta.", "Claude Code braucht deine Antwort.", "Claude Code が返答を待っています。") }
    static var notificationsHeader: String { tr("Notifications", "Notifications", "Notificaciones", "Mitteilungen", "通知") }
    static var notifyNeedsYouToggle: String { tr("When an agent needs you", "Quand un agent t'attend", "Cuando un agente te necesita", "Wenn ein Agent dich braucht", "エージェントが応答を求めたとき") }
    static var notifyFinishedToggle: String { tr("When an agent is done", "Quand un agent a terminé", "Cuando un agente termina", "Wenn ein Agent fertig ist", "エージェントが完了したとき") }
    static var breaksHeader: String { tr("Breaks", "Pauses", "Descansos", "Pausen", "休憩") }
    static var breaksToggle: String { tr("Remind me to take breaks", "Me rappeler de faire des pauses", "Recordarme descansar", "An Pausen erinnern", "休憩をリマインド") }
    static func breakEveryLabel(_ m: Int) -> String { tr("Every \(m) min of activity", "Toutes les \(m) min d'activité", "Cada \(m) min de actividad", "Alle \(m) Min. Aktivität", "作業 \(m) 分ごと") }
    static func breakLengthLabel(_ m: Int) -> String { tr("Break of \(m) min", "Pause de \(m) min", "Descanso de \(m) min", "Pause von \(m) Min.", "\(m) 分休憩") }
    static var shortcutsHeader: String { tr("Keyboard shortcuts", "Raccourcis clavier", "Atajos de teclado", "Tastenkürzel", "キーボードショートカット") }
    static var shortcutsEnable: String { tr("Global shortcuts", "Raccourcis globaux", "Atajos globales", "Globale Kurzbefehle", "グローバルショートカット") }
    static var scPanel: String { tr("Open the Relay panel", "Ouvrir le panneau Relay", "Abrir el panel de Relay", "Relay-Fenster öffnen", "Relay パネルを開く") }
    static var scWorkspace: String { tr("Open the workspace", "Ouvrir l'espace de travail", "Abrir el espacio de trabajo", "Arbeitsbereich öffnen", "ワークスペースを開く") }
    static var scFocusPane: String { tr("Go to pane 1 to 9", "Aller au panneau 1 à 9", "Ir al panel 1 a 9", "Zu Fenster 1 bis 9", "ペイン 1〜9 へ移動") }
    static var connected: String { tr("Connected to Claude Code", "Connecté à Claude Code", "Conectado a Claude Code", "Mit Claude Code verbunden", "Claude Code に接続済み") }
    static var notConnected: String { tr("Not connected", "Non connecté", "No conectado", "Nicht verbunden", "未接続") }
    static var disconnect: String { tr("Disconnect", "Déconnecter", "Desconectar", "Trennen", "接続解除") }
    static var connectExplain: String { tr("Relay adds HTTP hooks to ~/.claude/settings.json (a backup is kept). When Relay isn't running, Claude Code works exactly as before.",
                                           "Relay ajoute des hooks HTTP dans ~/.claude/settings.json (une copie de sauvegarde est gardée). Quand Relay n'est pas lancé, Claude Code fonctionne exactement comme avant.",
                                           "Relay añade hooks HTTP a ~/.claude/settings.json (con copia de seguridad). Sin Relay, Claude Code funciona como antes.",
                                           "Relay fügt HTTP-Hooks in ~/.claude/settings.json ein (mit Sicherung). Ohne Relay arbeitet Claude Code wie gewohnt.",
                                           "Relay は ~/.claude/settings.json に HTTP フックを追加します（バックアップあり）。Relay が動いていなければ Claude Code は従来通り動作します。") }
    static var serverLabel: String { tr("Local address", "Adresse locale", "Dirección local", "Lokale Adresse", "ローカルアドレス") }
    static var cardsHeader: String { tr("Permission cards", "Cartes d'autorisation", "Tarjetas de permiso", "Berechtigungskarten", "許可カード") }
    static var cardsToggle: String { tr("Answer Claude's permission requests from a card", "Répondre aux demandes d'autorisation depuis une carte", "Responder a los permisos desde una tarjeta", "Berechtigungen per Karte beantworten", "カードから許可に応答") }
    static func cardTimeoutLabel(_ m: Int) -> String { tr("Hand back to the terminal after \(m) min", "Rendre la main au terminal après \(m) min", "Devolver a la terminal tras \(m) min", "Nach \(m) Min. ans Terminal zurückgeben", "\(m) 分後にターミナルへ戻す") }
    static var cardsExplain: String { tr("While a card waits, Claude waits too. ⏎ allows; the terminal button lets you answer in the terminal as usual.",
                                         "Tant qu'une carte attend, Claude attend aussi. ⏎ autorise ; le bouton terminal te laisse répondre dans le terminal comme d'habitude.",
                                         "Mientras una tarjeta espera, Claude también. ⏎ permite; el botón de terminal te deja responder allí.",
                                         "Solange eine Karte wartet, wartet auch Claude. ⏎ erlaubt; die Terminal-Taste übergibt ans Terminal.",
                                         "カードの待機中は Claude も待ちます。⏎ で許可、ターミナルボタンで従来通りターミナルで応答。") }
    static var limitHeader: String { tr("Limit of a 5-hour window", "Limite d'une fenêtre de 5 h", "Límite de una ventana de 5 h", "Limit eines 5-Stunden-Fensters", "5時間枠の上限") }
    static var limitMode: String { tr("Limit", "Limite", "Límite", "Limit", "上限") }
    static var limitAuto: String { tr("Estimate from my busiest window", "Estimer d'après ma fenêtre la plus chargée", "Estimar según mi ventana más intensa", "Aus meinem intensivsten Fenster schätzen", "最も多い枠から推定") }
    static var limitManual: String { tr("Set it myself", "La fixer moi-même", "Fijarlo yo", "Selbst festlegen", "自分で設定") }
    static var tokensPerWindow: String { tr("Tokens per window", "Tokens par fenêtre", "Tokens por ventana", "Tokens pro Fenster", "1枠のトークン") }
    static var limitExplain: String { tr("Relay counts the tokens in Claude Code's local transcripts (input, output and cache writes). Anthropic doesn't publish exact limits, so the percentage is a guide.",
                                         "Relay compte les tokens dans les transcriptions locales de Claude Code (entrée, sortie et écritures de cache). Anthropic ne publie pas de limites exactes : le pourcentage est indicatif.",
                                         "Relay cuenta los tokens de las transcripciones locales de Claude Code. Anthropic no publica límites exactos: el porcentaje es orientativo.",
                                         "Relay zählt die Tokens in den lokalen Claude-Code-Protokollen. Anthropic veröffentlicht keine genauen Limits: der Prozentsatz ist ein Richtwert.",
                                         "Relay は Claude Code のローカル記録のトークンを数えます。正確な上限は公開されていないため、% は目安です。") }
    static var nowHeader: String { tr("Right now", "En ce moment", "Ahora", "Gerade", "現在") }
    static var currentWindow: String { tr("Current window", "Fenêtre en cours", "Ventana actual", "Aktuelles Fenster", "現在の枠") }
    static var limitLabel: String { tr("Limit", "Limite", "Límite", "Limit", "上限") }
    static var todayLabel: String { tr("Today", "Aujourd'hui", "Hoy", "Heute", "今日") }
    static var weekLabel: String { tr("Last 7 days", "7 derniers jours", "Últimos 7 días", "Letzte 7 Tage", "過去7日間") }
    static var tagline: String { tr("Pace your AI limits, run your agents together", "Gère tes limites IA, fais travailler tes agents ensemble", "Dosifica tus límites de IA y coordina tus agentes", "KI-Limits im Blick, Agenten im Team", "AI の上限を管理し、エージェントを並べて") }
    static func version(_ v: String) -> String { tr("Version \(v)", "Version \(v)", "Versión \(v)", "Version \(v)", "バージョン \(v)") }
    static var autoUpdates: String { tr("Check for updates automatically", "Rechercher les mises à jour automatiquement", "Buscar actualizaciones automáticamente", "Automatisch nach Updates suchen", "自動的にアップデートを確認") }
    static var sourceCode: String { tr("Source code on GitHub", "Code source sur GitHub", "Código fuente en GitHub", "Quellcode auf GitHub", "GitHub のソースコード") }
    static var license: String { tr("Free and open source (MIT)", "Gratuit et open source (MIT)", "Gratis y de código abierto (MIT)", "Kostenlos und quelloffen (MIT)", "無料・オープンソース（MIT）") }

    // MARK: Connection
    static var connectTitle: String { tr("Connect Claude Code to Relay?", "Connecter Claude Code à Relay ?", "¿Conectar Claude Code a Relay?", "Claude Code mit Relay verbinden?", "Claude Code を Relay に接続しますか？") }
    static var connectDetail: String { tr("Relay will add hooks to ~/.claude/settings.json so Claude Code tells it when a session starts, works, asks for permission or finishes. A backup of the file is kept. You can disconnect at any time in Settings.",
                                          "Relay va ajouter des hooks dans ~/.claude/settings.json pour que Claude Code le prévienne quand une session démarre, travaille, demande une autorisation ou termine. Une copie du fichier est gardée. Tu peux déconnecter à tout moment dans les réglages.",
                                          "Relay añadirá hooks a ~/.claude/settings.json para que Claude Code le avise de cada sesión. Se guarda una copia. Puedes desconectar en Ajustes.",
                                          "Relay fügt Hooks in ~/.claude/settings.json ein, damit Claude Code ihn über Sitzungen informiert. Eine Sicherung wird angelegt. Trennen jederzeit in den Einstellungen.",
                                          "Relay は ~/.claude/settings.json にフックを追加し、セッションの状態を受け取ります。バックアップを保存します。設定からいつでも解除できます。") }
    static var connectedTitle: String { tr("Claude Code is connected", "Claude Code est connecté", "Claude Code está conectado", "Claude Code ist verbunden", "Claude Code を接続しました") }
    static var connectedDetail: String { tr("New Claude Code sessions report to Relay. Sessions already open need to be restarted.",
                                            "Les nouvelles sessions Claude Code remontent dans Relay. Les sessions déjà ouvertes doivent être relancées.",
                                            "Las nuevas sesiones informan a Relay. Reinicia las que ya estaban abiertas.",
                                            "Neue Sitzungen melden sich bei Relay. Bereits offene Sitzungen neu starten.",
                                            "新しいセッションが Relay に表示されます。開いているセッションは再起動してください。") }
    static var connectFailed: String { tr("Couldn't change Claude Code's settings", "Impossible de modifier les réglages de Claude Code", "No se pudieron cambiar los ajustes de Claude Code", "Claude-Code-Einstellungen konnten nicht geändert werden", "Claude Code の設定を変更できませんでした") }

    // MARK: Welcome
    static var welcomeTitle: String { tr("Welcome to Relay", "Bienvenue dans Relay", "Te damos la bienvenida a Relay", "Willkommen bei Relay", "Relay へようこそ") }
    static var welcomeText: String { tr("Relay lives in your menu bar: it shows how much of your Claude Code window is left, the sessions running and the questions they ask. Its workspace (⌃⌥⌘W) runs several agents side by side.\n\nConnect Claude Code now?",
                                        "Relay vit dans ta barre de menus : il montre ce qu'il reste de ta fenêtre Claude Code, les sessions en cours et les questions qu'elles posent. Son espace de travail (⌃⌥⌘W) fait tourner plusieurs agents côte à côte.\n\nConnecter Claude Code maintenant ?",
                                        "Relay vive en la barra de menús: muestra cuánto queda de tu ventana de Claude Code, las sesiones y sus preguntas. Su espacio de trabajo (⌃⌥⌘W) ejecuta varios agentes lado a lado.\n\n¿Conectar Claude Code ahora?",
                                        "Relay lebt in der Menüleiste: verbleibendes Claude-Code-Fenster, laufende Sitzungen und ihre Fragen. Der Arbeitsbereich (⌃⌥⌘W) zeigt mehrere Agenten nebeneinander.\n\nClaude Code jetzt verbinden?",
                                        "Relay はメニューバーに常駐し、Claude Code の残り枠、実行中のセッション、その質問を表示します。ワークスペース（⌃⌥⌘W）で複数のエージェントを並べて実行できます。\n\n今すぐ Claude Code を接続しますか？") }
    static var welcomeLater: String { tr("Not Now", "Plus tard", "Ahora no", "Nicht jetzt", "後で") }
}
