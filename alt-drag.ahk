#Requires AutoHotkey v2.0
#SingleInstance Force
; Поведение окон как в XFCE:
;   Alt + ЛКМ (тащить)       — перемещение окна за любое место
;   Alt + двойной клик ЛКМ   — развернуть на весь экран / восстановить
;   Alt + ПКМ (тащить)       — изменение размера с ближайшей стороны/угла

; Корректные координаты на мониторах с разным масштабом
DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
CoordMode "Mouse", "Screen"
SetWinDelay -1
A_MenuMaskKey := "vkE8"   ; чтобы отпускание Alt не открывало меню окна

MIN_W := 150, MIN_H := 80
lastClickTime := 0, lastClickHwnd := 0

; Окно верхнего уровня под курсором (0, если это рабочий стол/панель задач)
WindowUnderMouse(&mx, &my) {
    MouseGetPos &mx, &my, &hwnd
    if !hwnd
        return 0
    hwnd := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")  ; GA_ROOT
    try cls := WinGetClass(hwnd)
    catch
        return 0
    if cls ~= "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd)$"
        return 0
    return hwnd
}

!LButton:: {
    global lastClickTime, lastClickHwnd
    hwnd := WindowUnderMouse(&mx, &my)
    if !hwnd
        return

    ; Двойной клик — переключить развёрнутое состояние
    now := A_TickCount
    if (hwnd = lastClickHwnd && now - lastClickTime <= DllCall("GetDoubleClickTime")) {
        lastClickTime := 0
        if WinGetMinMax(hwnd) = 1
            WinRestore hwnd
        else
            WinMaximize hwnd
        KeyWait "LButton"
        return
    }
    lastClickTime := now, lastClickHwnd := hwnd

    ; Ждём реального движения, чтобы одиночный клик не восстанавливал развёрнутое окно
    sx := mx, sy := my
    loop {
        if !GetKeyState("LButton", "P")
            return
        MouseGetPos &mx, &my
        if Abs(mx - sx) > 3 || Abs(my - sy) > 3
            break
        Sleep 5
    }
    lastClickTime := 0

    ; Развёрнутое окно сначала восстанавливаем, сохраняя положение курсора по горизонтали
    if WinGetMinMax(hwnd) = 1 {
        WinGetPos &x, , &w, , hwnd
        ratio := (mx - x) / w
        WinRestore hwnd
        WinGetPos , , &w, , hwnd
        WinMove mx - Round(w * ratio), my - 10, , , hwnd
    }

    WinGetPos &wx, &wy, , , hwnd
    while GetKeyState("LButton", "P") {
        MouseGetPos &cx, &cy
        if (cx != mx || cy != my) {
            wx += cx - mx, wy += cy - my
            mx := cx, my := cy
            try WinMove wx, wy, , , hwnd
        }
        Sleep 5
    }
}

!RButton:: {
    hwnd := WindowUnderMouse(&mx, &my)
    if !hwnd
        return

    ; Развёрнутое окно делаем обычным, сохранив текущие размеры
    if WinGetMinMax(hwnd) = 1 {
        WinGetPos &x, &y, &w, &h, hwnd
        WinRestore hwnd
        WinMove x, y, w, h, hwnd
    }

    WinGetPos &wx, &wy, &ww, &wh, hwnd
    if !ww || !wh
        return

    ; Какую сторону тянем: окно делится на трети по каждой оси
    ; dx/dy: -1 = левая/верхняя, 1 = правая/нижняя, 0 = не меняем
    fx := (mx - wx) / ww, fy := (my - wy) / wh
    dx := fx < 1/3 ? -1 : fx > 2/3 ? 1 : 0
    dy := fy < 1/3 ? -1 : fy > 2/3 ? 1 : 0
    if (dx = 0 && dy = 0) {
        ; Центр окна — берём ближайшую сторону
        dists := [fx, 1 - fx, fy, 1 - fy]
        m := 1
        loop 4
            if dists[A_Index] < dists[m]
                m := A_Index
        switch m {
            case 1: dx := -1
            case 2: dx := 1
            case 3: dy := -1
            case 4: dy := 1
        }
    }

    sx := mx, sy := my
    ox := wx, oy := wy, ow := ww, oh := wh
    while GetKeyState("RButton", "P") {
        MouseGetPos &cx, &cy
        if (cx != mx || cy != my) {
            mx := cx, my := cy
            ddx := cx - sx, ddy := cy - sy
            nx := ox, ny := oy, nw := ow, nh := oh
            if dx = 1
                nw := Max(MIN_W, ow + ddx)
            else if dx = -1 {
                nw := Max(MIN_W, ow - ddx)
                nx := ox + ow - nw
            }
            if dy = 1
                nh := Max(MIN_H, oh + ddy)
            else if dy = -1 {
                nh := Max(MIN_H, oh - ddy)
                ny := oy + oh - nh
            }
            try WinMove nx, ny, nw, nh, hwnd
        }
        Sleep 5
    }
}
