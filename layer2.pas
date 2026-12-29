(**
 * Simple Layer 2 (256x192, 256 colors) library for the ZX Spectrum Next.
 *
 * Include via $i, then call L2Init first. Replaces the RTL's TextColor,
 * TextBackground, ClrScr, Plot and Draw. (0, 0) is the top left corner.
 * Everything outside the screen is clipped.
 *)

{$ifndef SYS_ZXNEXT}
  {$error ZX Spectrum Next required.}
{$endif}

const
  Orange = 8;

  L2Normal: array[0..8] of Byte = ($00, $02, $A0, $A2, $14, $16, $B4, $B6, $AC);
  L2Bright: array[0..8] of Byte = ($00, $03, $E0, $E7, $1C, $1F, $FC, $FF, $F0);

var
  L2Fore, L2Back: Byte;         (* Color numbers 0..8 *)
  L2Ink, L2Paper: Byte;         (* Palette indices    *)
  L2IsBright: Boolean;
  L2X, L2Y: Integer;            (* Last plot position *)

procedure L2Enable; register; external 'l2_enable';
procedure L2SetPixel(X, Y, Color: Byte); register; external 'l2_set_pixel';
function L2GetPixel(X, Y: Byte): Byte; register; external 'l2_get_pixel';
procedure L2HLine(XY, Len, Color: Integer); register; external 'l2_hline';

{$l layer2.asm}
{$l l2hline.asm}

(* Passes the current colors on to the ROM. *)
procedure L2Update;
begin
  if L2IsBright then
  begin
    L2Ink := L2Bright[L2Fore];
    L2Paper := L2Bright[L2Back];
  end
  else
  begin
    L2Ink := L2Normal[L2Fore];
    L2Paper := L2Normal[L2Back];
  end;

  Write(#16, Chr(L2Ink), #17, Chr(L2Paper));
end;

(* Sets the color (0..8) for text, Plot, Draw and Rect. *)
procedure TextColor(Color: Integer);
begin
  if (Color >= 0) and (Color <= 8) then
  begin
    L2Fore := Color;
    L2Update;
  end;
end;

(* Sets the background color (0..8) for text and ClrScr. *)
procedure TextBackground(Color: Integer);
begin
  if (Color >= 0) and (Color <= 8) then
  begin
    L2Back := Color;
    L2Update;
  end;
end;

(* Switches both colors to their bright variants. *)
procedure BrightOn;
begin
  L2IsBright := True;
  L2Update;
end;

(* Switches both colors to their normal variants. *)
procedure BrightOff;
begin
  L2IsBright := False;
  L2Update;
end;

(* Clears the screen to the background color. *)
procedure ClrScr;
begin
  L2Update;
  Write(#14);
end;

(* Sets a pixel and makes it the start of the next Draw. *)
procedure Plot(X, Y: Integer);
begin
  L2X := X;
  L2Y := Y;

  if (X >= 0) and (X <= 255) and (Y >= 0) and (Y <= 191) then
    L2SetPixel(X, Y, L2Ink);
end;

(* Draws a line from the last position, relative to it (Bresenham). *)
procedure Draw(DX, DY: Integer);
var
  X, Y, EndX, EndY, SX, SY, Err, E2: Integer;
begin
  X := L2X;
  Y := L2Y;
  EndX := X + DX;
  EndY := Y + DY;

  if DX < 0 then SX := -1 else SX := 1;
  if DY < 0 then SY := -1 else SY := 1;

  DX := Abs(DX);
  DY := -Abs(DY);
  Err := DX + DY;

  Plot(X, Y);

  while (X <> EndX) or (Y <> EndY) do
  begin
    E2 := 2 * Err;

    if E2 >= DY then
    begin
      Err := Err + DY;
      X := X + SX;
    end;

    if E2 <= DX then
    begin
      Err := Err + DX;
      Y := Y + SY;
    end;

    Plot(X, Y);
  end;
end;

(* Draws a rectangle given two opposite corners (inclusive). Does not change
   the start of the next Draw. *)
procedure Rect(X1, Y1, X2, Y2: Integer; Fill: Boolean);
var
  I, T, XL, XR: Integer;
begin
  if X1 > X2 then begin T := X1; X1 := X2; X2 := T; end;
  if Y1 > Y2 then begin T := Y1; Y1 := Y2; Y2 := T; end;

  if (X2 >= 0) and (X1 <= 255) and (Y2 >= 0) and (Y1 <= 191) then
  begin
    XL := X1; if XL < 0 then XL := 0;
    XR := X2; if XR > 255 then XR := 255;

    for I := Y1 to Y2 do
      if (I >= 0) and (I <= 191) then
      begin
        if Fill or (I = Y1) or (I = Y2) then
          L2HLine(XL or (I shl 8), XR - XL + 1, L2Ink)
        else
        begin
          if X1 >= 0 then L2SetPixel(X1, I, L2Ink);
          if X2 <= 255 then L2SetPixel(X2, I, L2Ink);
        end;
      end;
  end;
end;

(* Enables Layer 2 and clears it to black on white, not bright. *)
procedure L2Init;
begin
  L2Enable;

  L2Fore := 0;
  L2Back := 7;
  L2IsBright := False;
  L2X := 0;
  L2Y := 0;

  ClrScr;
end;

(* Like L2Init, but white on black. Blackens Layer 2 before it is enabled, so
   that neither old contents nor a white screen flash up. *)
procedure L2InitBlack;
var
  Y: Integer;
begin
  for Y := 0 to 191 do L2HLine(Y shl 8, 256, 0);

  L2Enable;

  L2Fore := 7;
  L2Back := 0;
  L2IsBright := False;
  L2X := 0;
  L2Y := 0;

  ClrScr;
end;
