(* Title screens for titles.pas and movie.pas. Include after layer2.pas. *)

(* Prints S in the current ink in the scratch row 24, reads the pixels back
   and draws each set pixel as a Size x Size block on a Pitch raster, top left
   at (X, Y). Clears the scratch row afterwards. Paper must be black. *)
procedure BigText(S: String; X, Y, Pitch, Size: Integer);
var
  PX, PY, Ink: Integer;
begin
  Ink := L2Ink;
  GotoXY(1, 24);
  Write(S);

  for PY := 0 to 7 do
    for PX := 0 to 8 * Length(S) - 1 do
      if L2GetPixel(PX, 184 + PY) = Ink then
        Rect(X + Pitch * PX, Y + Pitch * PY,
             X + Pitch * PX + Size - 1, Y + Pitch * PY + Size - 1, True);

  L2Ink := 0;
  Rect(0, 184, 255, 191, True);
  L2Ink := Ink;
end;

(* X position that centers Len characters at the given Pitch. *)
function BigCenter(Len, Pitch: Integer): Integer;
begin
  BigCenter := (256 - 8 * Pitch * Len) div 2;
end;

(* Full screen title for the given day. Stays for the given time or until a key
   is pressed. The screen stays black. Call after L2Init. *)
procedure TitleScreen(Day, Seconds: Integer);
const
  Stripes: array[0..3] of Byte = (2, 6, 4, 5);   (* red, yellow, green, cyan *)
  Names: array[1..12] of String[21] =
    ('Dusty Shed', 'Fulminating Farmland', 'Foggy Forest', 'Perilous Pier',
     'Rhythmic Factory', 'Obscured Airfield', 'Lava Flows', 'Word Pass',
     'Peaceful Parlor', 'Icy Expanse', 'Sprawling Warehouse',
     'Unfathomable Workshop');
var
  S: String[2];
  X, I, J: Integer;
begin
  Write(#30, #8);                    (* 8 pixel characters *)
  Border(0);
  BrightOn;
  TextBackground(0);
  ClrScr;

  (* "Advent of" / "Code 2026": 3 x 3 raster with 2 x 2 blocks, one word
     per stripe color (red, yellow, green, cyan); a character is 24 pixels *)
  X := BigCenter(9, 3);
  TextColor(Stripes[0]);
  BigText('Advent', X, 20, 3, 2);
  TextColor(Stripes[1]);
  BigText('of', X + 7 * 24, 20, 3, 2);
  TextColor(Stripes[2]);
  BigText('Code', X, 50, 3, 2);
  TextColor(Stripes[3]);
  BigText('2026', X + 5 * 24, 50, 3, 2);

  (* "Day nn": solid 2 x 2 blocks *)
  Str(Day, S);
  if Length(S) < 2 then S := '0' + S;
  TextColor(7);
  BigText('Day ' + S, BigCenter(6, 2), 96, 2, 2);

  (* Name of the puzzle, not bright. BigText centers it to the pixel. *)
  BrightOff;
  TextColor(7);
  BigText(Names[Day], BigCenter(Length(Names[Day]), 1), 132, 1, 1);

  (* Rainbow stripes, bottom right, slanted like "/" *)
  BrightOn;
  for I := 0 to 3 do
  begin
    TextColor(Stripes[I]);
    for J := 0 to 23 do
    begin
      X := 193 + 8 * I + (23 - J);
      Rect(X, 164 + J, X + 7, 164 + J, True);
    end;
  end;

  X := 50 * Seconds;
  while (X > 0) and not KeyPressed do
  begin
    Inline($76);
    X := X - 1;
  end;
  if KeyPressed then ReadKey;
end;
