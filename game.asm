; Juego en modo EGA 640x350 con tiles y cámara
.model small

.stack 100h

.data

; ============================================================
;                    D E F I N I C I O N E S
; ============================================================

; Dimensiones de pantalla (EGA 640x350 16 colores)
SCREEN_W        EQU 640
SCREEN_H        EQU 350

; Altura del HUD en píxeles
HUD_H           EQU 30

; Tamaño de tile
TILE_SIZE       EQU 16       ; 16x16 píxeles

; Viewport (área visible del mundo)
; Usamos todo el ancho (40 tiles) y 20 tiles de alto (320 px) justo bajo el HUD (30 px)
VIEW_W_TILES    EQU 40
VIEW_H_TILES    EQU 20
VIEW_W_PIX      EQU VIEW_W_TILES*TILE_SIZE   ; 640
VIEW_H_PIX      EQU VIEW_H_TILES*TILE_SIZE   ; 320

; Origen de dibujado del mundo en pantalla (alineado al HUD)
ORIGIN_X        EQU 0
ORIGIN_Y        EQU HUD_H

; Colores EGA (0-15)
COL_BLACK   EQU 0
COL_BLUE    EQU 1
COL_GREEN   EQU 2
COL_CYAN    EQU 3
COL_RED     EQU 4
COL_MAG     EQU 5
COL_BROWN   EQU 6
COL_GRAY    EQU 7
COL_DGRAY   EQU 8
COL_LBLUE   EQU 9
COL_LGREEN  EQU 10
COL_LCYAN   EQU 11
COL_LRED    EQU 12
COL_LMAG    EQU 13
COL_YELLOW  EQU 14
COL_WHITE   EQU 15

; Códigos de tiles
T_FLOOR     EQU 0
T_WALL      EQU 1
T_RES1      EQU 2
T_RES2      EQU 3
T_RES3      EQU 4
T_PLAYER    EQU 5
T_WATER     EQU 6
T_GRASS     EQU 7
T_SAND      EQU 8

; Teclas
KEY_ESC     EQU 27
KEY_W       EQU 57h
KEY_A       EQU 41h
KEY_S       EQU 53h
KEY_D       EQU 44h
KEY_Q       EQU 51h
KEY_I       EQU 49h

; Dimensiones del mapa (50x50)
MAP_W       EQU 50
MAP_H       EQU 50
MAP_SIZE    EQU MAP_W*MAP_H    ; 2500 bytes

; Mitades del viewport y máximos de cámara
VIEW_W_HALF EQU (VIEW_W_TILES/2)   ; 20
VIEW_H_HALF EQU (VIEW_H_TILES/2)   ; 10
MAX_CAM_X   EQU (MAP_W - VIEW_W_TILES)   ; 10
MAX_CAM_Y   EQU (MAP_H - VIEW_H_TILES)   ; 30

; Tamaño de sprite (16x16)
SPRITE_SIZE EQU 256

; Buffer de lectura de archivos
BUF_SIZE    EQU 10000

; Variables de movimiento
prev_tx   DB 255
prev_ty   DB 255
moved     DB 0

; Variables de cámara (tile topleft visible)
cam_tx    DB 0
cam_ty    DB 0

; Inventario y HUD
inventory DB 0, 0, 0
show_inv  DB 0
show_hud  DB 1

; Progreso del juego
game_won  DB 0
obj_r1    DB 2
obj_r2    DB 2
obj_r3    DB 2

; Archivos
map_file      DB 'mapa.txt', 0
floor_file    DB 'suelo.txt', 0
wall_file     DB 'pared.txt', 0
res1_file     DB 'recur1.txt', 0
res2_file     DB 'recur2.txt', 0
res3_file     DB 'recur3.txt', 0
player_file   DB 'jugador.txt', 0
water_file    DB 'agua.txt', 0
grass_file    DB 'hierba.txt', 0
sand_file     DB 'arena.txt', 0

; Buffers de datos
mapa        DB MAP_SIZE DUP(?)
SPR_FLOOR   DB SPRITE_SIZE DUP(?)
SPR_WALL    DB SPRITE_SIZE DUP(?)
SPR_RES1    DB SPRITE_SIZE DUP(?)
SPR_RES2    DB SPRITE_SIZE DUP(?)
SPR_RES3    DB SPRITE_SIZE DUP(?)
SPR_PLAYER  DB SPRITE_SIZE DUP(?)
SPR_WATER   DB SPRITE_SIZE DUP(?)
SPR_GRASS   DB SPRITE_SIZE DUP(?)
SPR_SAND    DB SPRITE_SIZE DUP(?)

; Posición inicial del jugador (en tiles)
player_tx  DB 2
player_ty  DB 2

; Textos inventario
inv_header DB '=== INVENTARIO === (Presiona Q para cerrar)', '$'
inv_r1     DB 'Recurso Verde: $'
inv_r2     DB 'Recurso Azul: $'
inv_r3     DB 'Recurso Magenta: $'
inv_obj    DB 'Objetivo: 2 de cada tipo$', '$'

; Textos HUD
hud_title  DB 'PROGRESO DEL JUEGO', '$'
hud_r1     DB 'Verde: $'
hud_r2     DB 'Azul: $'
hud_r3     DB 'Magenta: $'
hud_obj    DB 'Objetivo: $'
hud_comp   DB 'COMPLETADO!$'
hud_incomp DB 'INCOMPLETO$'
hud_winmsg DB '¡FELICIDADES! Has ganado el juego.$'
hud_inst   DB 'I: HUD  Q: Inventario  ESC: Salir', '$'

; Mensajes
error_msg  DB 'Error: No se pudo cargar archivo: $'
file_not_found DB 'Archivo no encontrado$'
load_ok    DB 'Archivos cargados exitosamente$'

; Buffer temporal para lectura
buffer     DB BUF_SIZE DUP(?)

.code

; ============================================================
;                 P R O G R A M A   P R I N C I P A L
; ============================================================

start:
    mov ax, @data
    mov ds, ax

    ; Cargar archivos
    call LoadAllFiles

    ; Debug: mostrar mapa (texto)
    call DebugShowMap

    ; Video
    call InitVideo

    ; Inicializar cámara y dibujar
    call UpdateCamera
    call DrawMap
    call DrawPlayer
    call DrawHUD

MainLoop:
    call HandleInput
    cmp  al, KEY_ESC
    jne  ContinueGame
    jmp  ExitProgram

ContinueGame:
    call CheckWinCondition
    cmp [game_won], 1
    je  GameWonHandler

    cmp  byte ptr [moved], 1
    jne  NoRedraw

    ; Redibujar viewport completo tras movimiento (cámara puede cambiar)
    call RedrawAfterMovement

NoRedraw:
    jmp  MainLoop

GameWonHandler:
    jmp ShowWinScreen

ExitProgram:
    call RestoreText
    mov ax,4C00h
    int 21h

; ============================================================
;                    R U T I N A S
; ============================================================

; Cargar todos los archivos
LoadAllFiles PROC
    ; mapa (50x50)
    mov si, OFFSET map_file
    mov di, OFFSET mapa
    mov cx, MAP_SIZE
    call LoadTextFile

    ; sprites
    mov si, OFFSET floor_file
    mov di, OFFSET SPR_FLOOR
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET wall_file
    mov di, OFFSET SPR_WALL
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET res1_file
    mov di, OFFSET SPR_RES1
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET res2_file
    mov di, OFFSET SPR_RES2
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET res3_file
    mov di, OFFSET SPR_RES3
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET player_file
    mov di, OFFSET SPR_PLAYER
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET water_file
    mov di, OFFSET SPR_WATER
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET grass_file
    mov di, OFFSET SPR_GRASS
    mov cx, SPRITE_SIZE
    call LoadTextFile

    mov si, OFFSET sand_file
    mov di, OFFSET SPR_SAND
    mov cx, SPRITE_SIZE
    call LoadTextFile

    ret
LoadAllFiles ENDP

; Carga un archivo de texto en memoria y parsea datos (0..F)
LoadTextFile PROC
    push ax
    push bx
    push dx
    push si
    push di
    push cx

    ; Abrir
    mov ah, 3Dh
    mov al, 0
    mov dx, si
    int 21h
    jc  LoadError
    mov bx, ax           ; handle

    ; Leer al buffer temporal grande
    mov ah, 3Fh
    mov dx, OFFSET buffer
    mov cx, BUF_SIZE
    int 21h
    jc  LoadError

    ; Cerrar
    mov ah, 3Eh
    mov bx, bx
    int 21h

    ; Parsear al destino: si=buffer, di=destino, cx=tamaño destino
    mov si, OFFSET buffer
    pop cx               ; tamaño real esperado
    call ParseTextData
    jmp LoadDone

LoadError:
    mov dx, OFFSET error_msg
    mov ah, 09h
    int 21h
    mov dx, si
    mov ah, 09h
    int 21h
    mov ax, 4C01h
    int 21h

LoadDone:
    pop di
    pop si
    pop dx
    pop bx
    pop ax
    ret
LoadTextFile ENDP

; Convierte texto (separado por espacios, comas, CR/LF) a bytes 0..15
ParseTextData PROC
    push ax
    push si
    push di

NextOut:
    cmp cx, 0
    je  Done

SkipSep:
    mov al, [si]
    cmp al, 0
    je  Done
    cmp al, ' '
    je  IncSI
    cmp al, ','
    je  IncSI
    cmp al, 13
    je  IncSI
    cmp al, 10
    je  IncSI
    cmp al, '0'
    jb   IncSI
    cmp al, '9'
    jbe  IsNum
    cmp al, 'A'
    jb   Lower
    cmp al, 'F'
    jbe  IsHexU
Lower:
    cmp al, 'a'
    jb   IncSI
    cmp al, 'f'
    ja   IncSI
    sub  al, 'a'
    add  al, 10
    jmp  Store
IsHexU:
    sub  al, 'A'
    add  al, 10
    jmp  Store
IsNum:
    sub  al, '0'
Store:
    mov  [di], al
    inc  di
    dec  cx
    inc  si
    jmp  NextOut

IncSI:
    inc si
    jmp SkipSep

Done:
    pop di
    pop si
    pop ax
    ret
ParseTextData ENDP

; Actualiza cámara para centrar al jugador y clamp a bordes
UpdateCamera PROC
    push ax
    push bx

    ; cam_tx
    xor ax, ax
    mov al, [player_tx]
    cmp ax, VIEW_W_HALF
    jb  CamXToZero
    sub ax, VIEW_W_HALF
    cmp ax, MAX_CAM_X
    jbe CamXSet
    mov ax, MAX_CAM_X
    jmp CamXSet
CamXToZero:
    xor ax, ax
CamXSet:
    mov [cam_tx], al

    ; cam_ty
    xor ax, ax
    mov al, [player_ty]
    cmp ax, VIEW_H_HALF
    jb  CamYToZero
    sub ax, VIEW_H_HALF
    cmp ax, MAX_CAM_Y
    jbe CamYSet
    mov ax, MAX_CAM_Y
    jmp CamYSet
CamYToZero:
    xor ax, ax
CamYSet:
    mov [cam_ty], al

    pop bx
    pop ax
    ret
UpdateCamera ENDP

; Redibuja viewport y HUD tras movimiento
RedrawAfterMovement PROC
    push ax
    push bx
    push cx
    push dx
    push si

    call UpdateCamera
    call DrawMap
    call DrawPlayer

    cmp [show_hud], 1
    jne NoHUDUpdate
    call DrawHUD

NoHUDUpdate:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax

    mov  byte ptr [moved], 0
    ret
RedrawAfterMovement ENDP

; Video
InitVideo PROC
    mov ax,0010h
    int 10h
    ret
InitVideo ENDP

RestoreText PROC
    mov ax,0003h
    int 10h
    ret
RestoreText ENDP

; Dibuja un pixel (usado por DrawSpriteAt)
PutPixel PROC
    push bx
    mov ah,0Ch
    mov bh,0
    int 10h
    pop bx
    ret
PutPixel ENDP

; Dibuja sprite 16x16 en (CX,DX), SI->sprite, color 0 transparente
DrawSpriteAt PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp

    mov di, 0            ; índice en sprite
    mov bx, 0            ; fila
RowSpr:
    mov bp, 0            ; columna
ColSpr:
    push si
    add  si, di
    mov  al, [si]
    pop  si

    cmp  al, 0
    je   SkipPix

    push cx
    push dx
    mov  ah, 0Ch
    mov  bh, 0
    add  cx, bp
    add  dx, bx
    int  10h
    pop  dx
    pop  cx

SkipPix:
    inc  bp
    inc  di
    cmp  bp, 16
    jl   ColSpr

    inc  bx
    cmp  bx, 16
    jl   RowSpr

    pop  bp
    pop  di
    pop  si
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
DrawSpriteAt ENDP

; Dibuja SOLO el viewport visible según cam_tx/cam_ty
DrawMap PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp

    xor bp, bp          ; rowCount = 0..VIEW_H_TILES-1
RowLoop:
    ; rowIndex = cam_ty + rowCount
    mov dl, [cam_ty]    ; DL = cam_ty
    xor dh, dh
    add dx, bp          ; DX = rowIndex

    ; rowBase = rowIndex * MAP_W
    mov ax, dx
    mov bx, MAP_W
    mul bx              ; DX:AX = rowIndex * MAP_W
    mov di, ax          ; DI = rowBase

    ; startIndex = rowBase + cam_tx
    xor ax, ax
    mov al, [cam_tx]
    add di, ax          ; DI = startIndex

    xor bx, bx          ; colCount = 0..VIEW_W_TILES-1
ColLoop:
    ; index = startIndex + colCount
    mov ax, di
    add ax, bx
    mov si, ax          ; SI = index (temporal)

    mov al, mapa[si]

    ; seleccionar sprite
    cmp al, T_WALL
    je  UseWall
    cmp al, T_RES1
    je  UseRes1
    cmp al, T_RES2
    je  UseRes2
    cmp al, T_RES3
    je  UseRes3
    cmp al, T_WATER
    je  UseWater
    cmp al, T_GRASS
    je  UseGrass
    cmp al, T_SAND
    je  UseSand
    mov si, OFFSET SPR_FLOOR
    jmp SpriteReady
UseWall:
    mov si, OFFSET SPR_WALL
    jmp SpriteReady
UseRes1:
    mov si, OFFSET SPR_RES1
    jmp SpriteReady
UseRes2:
    mov si, OFFSET SPR_RES2
    jmp SpriteReady
UseRes3:
    mov si, OFFSET SPR_RES3
    jmp SpriteReady
UseWater:
    mov si, OFFSET SPR_WATER
    jmp SpriteReady
UseGrass:
    mov si, OFFSET SPR_GRASS
    jmp SpriteReady
UseSand:
    mov si, OFFSET SPR_SAND

SpriteReady:
    ; CX = X pantalla = ORIGIN_X + colCount*16
    mov ax, bx          ; colCount
    mov cl, 4
    shl ax, 1           ; *2
    shl ax, 1           ; *4
    shl ax, 1           ; *8
    shl ax, 1           ; *16 (4 shifts)
    add ax, ORIGIN_X
    mov cx, ax

    ; DX = Y pantalla = ORIGIN_Y + rowCount*16
    mov ax, bp          ; rowCount
    shl ax, 1
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add ax, ORIGIN_Y
    mov dx, ax

    call DrawSpriteAt

    inc bx
    cmp bx, VIEW_W_TILES
    jl  ColLoop

    inc bp
    cmp bp, VIEW_H_TILES
    jl  RowLoop

    pop bp
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
DrawMap ENDP

; Dibuja jugador relativo a la cámara
DrawPlayer PROC
    push ax
    push bx
    push cx
    push dx
    push si

    ; X = ORIGIN_X + (player_tx - cam_tx)*16
    mov al, [player_tx]
    sub al, [cam_tx]
    mov bl, TILE_SIZE
    mul bl              ; AL*BL -> AX
    add ax, ORIGIN_X
    mov cx, ax

    ; Y = ORIGIN_Y + (player_ty - cam_ty)*16
    mov al, [player_ty]
    sub al, [cam_ty]
    mov bl, TILE_SIZE
    mul bl
    add ax, ORIGIN_Y
    mov dx, ax

    mov si, OFFSET SPR_PLAYER
    call DrawSpriteAt

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
DrawPlayer ENDP

; Debug: mostrar mapa en texto
DebugShowMap PROC
    push ax bx cx dx si di

    mov ax, 0003h
    int 10h

    mov si, OFFSET mapa
    mov cx, MAP_SIZE
    mov di, 0

DebugLoop:
    mov al, [si]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov al, ' '
    int 10h

    inc si
    inc di

    mov ax, di
    mov bl, MAP_W
    div bl              ; AL=cociente, AH=residuo
    cmp ah, 0
    jne NoNewLine

    mov al, 13
    int 10h
    mov al, 10
    int 10h

NoNewLine:
    loop DebugLoop

    mov ah, 00h
    int 16h

    pop di si dx cx bx ax
    ret
DebugShowMap ENDP

; Recolectar recurso bajo el jugador
CollectResource PROC
    push ax
    push bx
    push cx
    push dx
    push si

    mov al, [player_ty]
    xor ah, ah
    mov bl, MAP_W
    xor bh, bh
    mul bl
    mov bl, [player_tx]
    xor bh, bh
    add ax, bx
    mov si, ax
    mov al, mapa[si]

    cmp al, T_RES1
    je  CollectRes1
    cmp al, T_RES2
    je  CollectRes2
    cmp al, T_RES3
    je  CollectRes3
    jmp CollectDone

CollectRes1:
    inc byte ptr [inventory]
    mov byte ptr mapa[si], T_FLOOR
    jmp CollectDone

CollectRes2:
    inc byte ptr [inventory+1]
    mov byte ptr mapa[si], T_FLOOR
    jmp CollectDone

CollectRes3:
    inc byte ptr [inventory+2]
    mov byte ptr mapa[si], T_FLOOR

CollectDone:
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
CollectResource ENDP

; Inventario en modo texto
ShowInventory PROC
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, 0003h
    int 10h

    mov ax, 0600h
    mov bh, 07h
    mov cx, 0000h
    mov dx, 184Fh
    int 10h

    mov ah, 02h
    mov bh, 0
    mov dh, 5
    mov dl, 20
    int 10h

    mov dx, OFFSET inv_header
    mov ah, 09h
    int 21h

    mov ah, 02h
    mov dh, 8
    mov dl, 25
    int 10h

    mov dx, OFFSET inv_r1
    mov ah, 09h
    int 21h

    mov al, [inventory]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 02h
    mov dh, 10
    mov dl, 25
    int 10h

    mov dx, OFFSET inv_r2
    mov ah, 09h
    int 21h

    mov al, [inventory+1]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 02h
    mov dh, 12
    mov dl, 25
    int 10h

    mov dx, OFFSET inv_r3
    mov ah, 09h
    int 21h

    mov al, [inventory+2]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 02h
    mov dh, 14
    mov dl, 25
    int 10h

    mov dx, OFFSET inv_obj
    mov ah, 09h
    int 21h

WaitForQ:
    mov ah, 00h
    int 16h
    cmp al, KEY_Q
    jne WaitForQ

    mov ax, 0010h
    int 10h

    ; Recalcular cámara y redibujar
    call UpdateCamera
    call DrawMap
    call DrawPlayer
    call DrawHUD

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
ShowInventory ENDP

; HUD superior
DrawHUD PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di

    mov cx, 0
    mov dx, 0
    mov al, COL_BLACK
    mov ah, 0Ch
    mov bh, 0

HUDBackground:
    int 10h
    inc cx
    cmp cx, SCREEN_W
    jl HUDBackground

    mov cx, 0
    inc dx
    cmp dx, HUD_H
    jl HUDBackground

    mov cx, 0
    mov dx, HUD_H
    mov al, COL_WHITE
HUDTopBorder:
    int 10h
    inc cx
    cmp cx, SCREEN_W
    jl HUDTopBorder

    mov ax, 0200h
    mov bh, 0
    mov dh, 1
    mov dl, 2
    int 10h

    mov si, OFFSET hud_title
    call WriteHUDText

    mov dh, 1
    mov dl, 40
    mov ah, 02h
    int 10h

    mov si, OFFSET hud_r1
    call WriteHUDText

    mov al, [inventory]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov dh, 1
    mov dl, 50
    mov ah, 02h
    int 10h

    mov si, OFFSET hud_r2
    call WriteHUDText

    mov al, [inventory+1]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov dh, 1
    mov dl, 60
    mov ah, 02h
    int 10h

    mov si, OFFSET hud_r3
    call WriteHUDText

    mov al, [inventory+2]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov dh, 1
    mov dl, 70
    mov ah, 02h
    int 10h

    mov si, OFFSET hud_obj
    call WriteHUDText

    call CheckWinCondition
    cmp [game_won], 1
    jne ObjIncomplete

    mov si, OFFSET hud_comp
    call WriteHUDText
    jmp Instructions

ObjIncomplete:
    mov si, OFFSET hud_incomp
    call WriteHUDText

Instructions:
    mov dh, 2
    mov dl, 2
    mov ah, 02h
    int 10h

    mov si, OFFSET hud_inst
    call WriteHUDText

    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
DrawHUD ENDP

; Escribir texto terminado en '$'
WriteHUDText PROC
    push ax
    push si

WriteLoop:
    mov al, [si]
    cmp al, '$'
    je WriteDone
    mov ah, 0Eh
    int 10h
    inc si
    jmp WriteLoop

WriteDone:
    pop si
    pop ax
    ret
WriteHUDText ENDP

; Condición de victoria
CheckWinCondition PROC
    push ax
    push bx

    mov al, [inventory]
    cmp al, [obj_r1]
    jl NotWon

    mov al, [inventory+1]
    cmp al, [obj_r2]
    jl NotWon

    mov al, [inventory+2]
    cmp al, [obj_r3]
    jl NotWon

    mov [game_won], 1
    jmp CheckDone

NotWon:
    mov [game_won], 0

CheckDone:
    pop bx
    pop ax
    ret
CheckWinCondition ENDP

; Pantalla de victoria
ShowWinScreen PROC
    push ax
    push bx
    push cx
    push dx
    push si

    mov ax, 0003h
    int 10h

    mov ax, 0600h
    mov bh, 2Fh
    mov cx, 0000h
    mov dx, 184Fh
    int 10h

    mov ah, 02h
    mov bh, 0
    mov dh, 10
    mov dl, 25
    int 10h

    mov dx, OFFSET hud_winmsg
    mov ah, 09h
    int 21h

    mov ah, 02h
    mov dh, 12
    mov dl, 30
    int 10h

    mov dx, OFFSET inv_r1
    mov ah, 09h
    int 21h

    mov al, [inventory]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 02h
    mov dh, 13
    mov dl, 30
    int 10h

    mov dx, OFFSET inv_r2
    mov ah, 09h
    int 21h

    mov al, [inventory+1]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 02h
    mov dh, 14
    mov dl, 30
    int 10h

    mov dx, OFFSET inv_r3
    mov ah, 09h
    int 21h

    mov al, [inventory+2]
    add al, '0'
    mov ah, 0Eh
    int 10h

    mov ah, 00h
    int 16h

    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
ShowWinScreen ENDP

; Entrada del usuario
HandleInput PROC
    push bx
    push cx
    push dx

    mov ah,00h
    int 16h

    cmp al, KEY_Q
    je  ShowInv

    cmp al, KEY_I
    je  ToggleHUD

    mov bl, [player_tx]
    mov bh, [player_ty]

    cmp al, KEY_W
    je  GoUp
    cmp al, KEY_S
    je  GoDown
    cmp al, KEY_A
    je  GoLeft
    cmp al, KEY_D
    je  GoRight
    jmp DoneHI

ShowInv:
    call ShowInventory
    jmp DoneHI

ToggleHUD:
    xor [show_hud], 1
    call UpdateCamera
    call DrawMap
    call DrawPlayer
    cmp [show_hud], 1
    jne DoneHI
    call DrawHUD
    jmp DoneHI

GoUp:
    cmp bh, 0
    je  DoneHI
    dec bh
    jmp TryMove

GoDown:
    cmp bh, MAP_H-1
    je  DoneHI
    inc bh
    jmp TryMove

GoLeft:
    cmp bl, 0
    je  DoneHI
    dec bl
    jmp TryMove

GoRight:
    cmp bl, MAP_W-1
    je  DoneHI
    inc bl

TryMove:
    mov dl, bh
    xor dh, dh
    mov ax, dx
    mov cx, MAP_W
    mul cx
    xor ch, ch
    mov cl, bl
    add ax, cx
    mov si, ax
    mov al, mapa[si]

    cmp al, T_WALL
    je  DoneHI

    mov al, [player_tx]
    mov [prev_tx], al
    mov al, [player_ty]
    mov [prev_ty], al

    mov [player_tx], bl
    mov [player_ty], bh

    mov byte ptr [moved], 1

    call CollectResource

DoneHI:
    pop dx
    pop cx
    pop bx
    ret
HandleInput ENDP

END start
