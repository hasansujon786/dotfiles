#Requires AutoHotkey v2.0
#Warn ; Enable warnings to assist with detecting common errors.
; SendMode Input ; Recommended for new scripts due to its superior speed and reliability.
SetWorkingDir(A_ScriptDir) ; Ensures a consistent starting directory.
#SingleInstance Force ; C:\Users\%USERNAME%\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup\

#Include %A_ScriptDir%\core\GuiEnhancerKit.ahk
#Include %A_ScriptDir%\core\utils.ahk
#Include %A_ScriptDir%\core\win_layout.ahk
#Include %A_ScriptDir%\core\win_control.ahk
#Include %A_ScriptDir%\core\sound.ahk
; #Include %A_ScriptDir%\core\vert_desktop.ahk
#Include %A_ScriptDir%\core\vim_explorer.ahk
#Include %A_ScriptDir%\core\automation_mode.ahk
#Include %A_ScriptDir%\leader.ahk
#Include %A_ScriptDir%\grid.ahk

; Reload / Execute script
::rscript::
!f5:: {
	spGui := Gui("+ToolWindow +AlwaysOnTop -Sysmenu Disabled", "")
	spGui.SetFont("s10", "Segoe UI")
	spGui.Add("Text", "Center", "    AHK Reloaded...    `n`n")
	spGui.Show("NoActivate AutoSize")
	Sleep(300)
	spGui.Destroy
	Run("C:\Users\" A_UserName "\dotfiles\scripts\ahk\main.ahk")
}
^!#ESC:: suspendAHK()

;******************************************************************************
; Leader
;******************************************************************************
#a:: ActiveLeaderMode()
#HotIf leaderPressed
q:: leader("q", () => toggleBluetooth())
p:: leader("p", () => toggleAlwaysOnTop())
a:: leader("a", () => send("#{a}"))
m:: leader("m", () => selectMic())
+m:: leader("M", () => showMicPanel())
s:: leader("s", () => showVolMixer())
g:: leader("g", () => ToggleGrid(), GridToggleCallback)
#k:: leader("#k", () => toggleKanata())
MButton:: leader("MB", () => enterAutoClikMode())
LWin:: return
#HotIf

#InputLevel 1
!\:: Send("\")
\:: ActiveLQuickeaderMode()
#HotIf qleaderPressed
\:: quickleader("\", () => alternateTab())
e:: quickleader("e", () => ToggleApp("wezterm-gui.exe"))
f:: quickleader("f", () => ToggleExplorer())
d:: quickleader("d", () => ToggleApp("zen.exe", "", "MozillaDialogClass"))
x:: quickleader("x", () => ToggleApp("msedge.exe"))
v:: quickleader("x", () => ToggleApp("PotPlayerMini64.exe"))
c:: quickleader("c", () => ToggleApp("chrome.exe"))
i:: quickleader("i", () => ToggleApp("Insomnia-12.3.1.exe", "C:/Users/" A_UserName "/scoop/apps/insomnia/current/Insomnia.exe"))
t:: quickleader("t", () => ToggleApp("telegram.exe", "C:/Users/" A_UserName "/AppData/Roaming/Telegram Desktop/Telegram.exe"))
w:: quickleader("w", () => ToggleApp("WhatsApp.Root.exe"))
z:: quickleader("z", () => FocusZenPiP())
#HotIf

;******************************************************************************
; Keymaps
;******************************************************************************
; #q::Send("!{f4}")
!PgUp::Home
!PgDn::End
!SPACE:: Send("^{SPACE}")
!;:: SendInput("{AppsKey}") ; Show menu
^#b:: showCalendar()
#Capslock:: toggleCapsLosck()
SetCapsLockState("AlwaysOff")

; Screenshot
#`:: takeScreenshot()
^#`:: openNewestFile("C:\Users\" A_UserName "\Pictures\Screenshots\*.*")
!#`:: openNewestFile("C:\Users\" A_UserName "\Downloads\*.*")
PrintScreen:: Send("#+{s}")
~LWin & MButton:: Send("#+{s}")

; Audio Control
; Del:: Send("{Volume_Mute}")
Pause:: Send("{Media_Play_Pause}")
#Del:: Send("{Media_Play_Pause}") ; Play/Pause
#PgUp:: Send("{Media_Prev}")      ; Next track
#PgDn:: Send("{Media_Next}")      ; Previous track
!#k:: togleSelectedMic()
; #PgUp:: volup()
; #PgDn:: voldown()
; #HotIf winIsMouseOver("ahk_class Shell_TrayWnd")
; ~LAlt & WheelUp:: volup()
; ~LAlt & WheelDown:: voldown()
; #HotIf

;******************************************************************************
; Window management
;******************************************************************************
!1:: Send("#1")
!2:: Send("#2")
!3:: Send("#3")
!4:: Send("#4")
!5:: Send("#5")
!6:: Send("#6")
!7:: Send("#7")
!8:: Send("#8")
!9:: Send("#9")
; #InputLevel 1
; !\:: Send("\")
; \:: alternateTab()
!`:: switchBetweenSameApps()
*Capslock:: ctrlAndAltTab()
*Capslock up:: ctrlAndAltTabStop()

; Window Transparency
^#.:: toggleTransparency()
^#>:: increaseTransparency()
^#<:: decreaseTransparency()

; #m:: Minimize all windows
; +#m:: Restore only minimized windows
^#m:: toggleWinMinimize()
#Enter:: toggleWinMaximize()
#Esc:: winRestoreAndCenter()
#,:: Send("{f11}")

#HotIf not WinActive("ahk_exe wezterm-gui.exe")
; Nav through tabs
![:: SendInput("^+{tab}")
!]:: SendInput("^{tab}")
; Move tabs
+![:: SendInput("^+{PgUp}")
+!]:: SendInput("^+{PgDn}")
#HotIf

; #HotIf isMouseGridInactive()
; $Escape:: superEscape()
; #HotIf

; Vertual Desktop
#[:: navToDesktop("left")
#]:: navToDesktop("right")
#HotIf winIsMouseOver("ahk_class Shell_TrayWnd") && MouseInRightCorner()
; Switch Vertual Desktops
WheelUp:: Send("^#{Left}")
WheelDown:: Send("^#{Right}")
#HotIf

MouseInRightCorner() {
	MouseGetPos(&mx, &my)
	screenW := SysGet(78)   ; SM_CXVIRTUALSCREEN  — full screen width
	return mx > screenW - 200   ; true if cursor is within 200px of the right edge
}

;******************************************************************************
; Layout
;******************************************************************************
global layout_loading := 0
global current_layout := 0

#p:: changeLayoutTo("code")
#o:: changeLayoutTo("focus_custom")
#':: toggleLayout()

#HotIf layout_loading
LWin:: return
#HotIf

; #[::winPinToSide("left", true)
; #]::winPinToSide("right", true)

;******************************************************************************
; Vim Mode
;******************************************************************************
isMouseGridInactive() {
	return !IsSet(mouseGridActive) || mouseGridActive = 0
}

#/:: SendInput("^!{Tab}")

#HotIf (WinActive("Volume Control")
	or WinActive("Sound")
	or WinActive("Quick settings")
	or WinActive("Task View")
	or WinActive("Task Switching")
	or WinActive("Notification Center")
	or WinActive("Picture-in-Picture") and WinActive("ahk_exe zen.exe")
) and isMouseGridInactive()

; *WheelDown::Send {Blind}{Tab}
; *WheelUp::Send {Blind}+{Tab}

q:: Send("{Esc}")
l:: Send("{Right}")
h:: Send("{Left}")
j:: Send("{Down}")
k:: Send("{Up}")
o:: Send("{Enter}")
x:: Send("{Delete}")
d:: Send("{PgDn}")
u:: Send("{PgUp}")
#HotIf

#HotIf (WinActive("Task View") or WinActive("Task Switching")) and isMouseGridInactive()
; manage workspace
+n:: Send("^#d")
+x:: Send("^#{F4}")
[:: navToDesktop("left")
]:: navToDesktop("right")
#HotIf

; Global arrow (home row)
#HotIf not WinActive("ahk_exe WindowsTerminal.exe")
	and not WinActive("ahk_exe alacritty.exe")
	and not WinActive("ahk_exe wezterm-gui.exe")
	and not WinActive("ahk_exe noctty.exe")
	and not WinActive("ahk_exe Code.exe")
	and not WinActive("ahk_exe Antigravity IDE.exe")

!j:: SendInput("{Down}")
!k:: SendInput("{Up}")
!h:: SendInput("{Left}")
!l:: SendInput("{Right}")
!p:: Send("{Up}")
!n:: Send("{Down}")

; emacs-standard
!f:: Send("^{Right}")
!b:: Send("^{Left}")
+!f:: Send("^+{Right}")
+!b:: Send("^+{Left}")
#HotIf

!Backspace:: SendInput("^{Backspace}")

; PotPlayer
#HotIf WinActive("ahk_class PotPlayer64") and isMouseGridInactive()
l:: Send("{Right}")
h:: Send("{Left}")
j:: Send("{Down}")
k:: Send("{Up}")

q:: Send("{Esc}")
0:: Send("{Backspace}")

-:: Send("{F6}")
f:: Send("{Enter}")

; next/previous video
+p:: Send("{PgUp}")
+n:: Send("{PgDn}")

; Playback speed
<:: Send("{x}")
>:: Send("{c}")

; next/previous frame
,:: Send("{d}")
.:: Send("{f}")

; Subtitle
c:: Send("!{h}")
_:: Send("!{PgDn}")
+:: Send("!{PgUp}")
#HotIf

#HotIf WinActive("Command Palette") and isMouseGridInactive()
Tab:: Send("{Down}")
+Tab:: Send("{Up}")
!p:: Send("{Up}")
!n:: Send("{Down}")
#HotIf

;******************************************************************************
; Mac-style mappings (Win key as Cmd)
;******************************************************************************
; Tabs
; Win+Tab = Alt+Tab switcher: hold Win, tap Tab to cycle, release Win to switch
#Tab:: {
	if !GetKeyState("Alt")
		Send("{Blind}{Alt down}")
	Send("{Blind}{Tab}")
}
#+Tab:: {
	if !GetKeyState("Alt")
		Send("{Blind}{Alt down}")
	Send("{Blind}+{Tab}")
}
~LWin up::
~RWin up:: {
	if GetKeyState("Alt")
		Send("{Blind}{Alt up}")
}
#t:: Send("^{t}")          ; New tab
#+t:: Send("^+{t}")        ; Reopen closed tab
#w:: Send("^{w}")          ; Close tab/window

; Clipboard
#c:: Send("^c")            ; Copy
#x:: Send("^x")            ; Cut
#v:: Send("^v")            ; Paste
#z:: Send("^z")            ; Undo
#+z:: Send("^+{z}")        ; Redo

; Text
#f:: Send("^f")            ; Find
#g:: Send("^g")            ; Find next
#b:: Send("^b")            ; Bold
#i:: Send("^i")            ; Italic
#u:: Send("^u")            ; Underline

; App
#n:: Send("^n")            ; New
#r:: Send("{F5}")          ; Reload/refresh
#q:: Send("!{f4}")         ; Quit app
#s:: Send("^s")            ; Save (conflicts with voice #s)
#Backspace:: Send("{Del}") ; Delete

^#y:: Send("#v")           ; Open Clipboard history
$^#x:: {
    KeyWait("Ctrl")        ; Wait until you physically release the Ctrl key
    Send("#x")             ; Open the Quick Link menu cleanly with focus
}

; Conflicts with existing bindings - kept commented
; #a:: Send("^a")          ; Select all (conflicts with leader #a)
; #p:: Send("^p")          ; Print (conflicts with layout #p)
; #o:: Send("^o")          ; Open (conflicts with layout #o)
