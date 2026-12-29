{ Credits, used by credits.pas and movie.pas. Include layer0.pas before this
  and layer2.pas (if needed) only after it.

  PlayCredits scrolls the text from credits.txt through the screen from
  bottom to top, pixel row by pixel row. Any key stops it.

  Lines of up to MaxWide characters appear in letters of 16 x 16 pixels,
  longer ones (up to 32) in 8 x 16. Everything is centered. Umlauts (UTF-8)
  work.

  Runs in Layer 0. Only the pixels are scrolled, the attributes stay where
  they are: the text moves through a fixed color gradient. }

const
  CreditsFile = '../credits.txt';

  MaxWide = 0;         { 0 = all narrow, 16 = short lines wide }
  FramesPerRow = 2;    { 1 = 50 pixel rows per second, 2 = 25, ... }
  LineGap = 8;         { Pixel rows between two lines of text }
  EmptyLine = 12;      { Height of an empty line }

  { Color for each character row, top to bottom. 64 and up = bright. }
  Colors: array[0..23] of Byte =
    (1, 65, 5, 69, 4, 68, 71, 71, 71, 71, 71, 71,
     71, 71, 71, 71, 71, 71, 70, 6, 66, 2, 67, 3);

  { Doubles the width of four pixels }
  Wide: array[0..15] of Byte =
    ($00, $03, $0C, $0F, $30, $33, $3C, $3F,
     $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF);

type
  TextLine = String[32];

var
  T: Text;
  S: String;
  L: TextLine;                         { current line, without UTF-8 }
  Dots: array[1..32] of Boolean;       { character has umlaut dots }
  Row: array[0..31] of Byte;           { new pixel row }
  Stop: Boolean;

procedure ScrollUp(Row: Integer); register; external 'cr_scroll';

{$l credits.asm}

(* Copies S to L. Umlauts become a letter plus an entry in Dots. *)
procedure Decode;
var
  I: Integer;
  C: Char;
  D: Boolean;
begin
  L := '';
  I := 1;

  while (I <= Length(S)) and (Length(L) < 32) do
  begin
    C := S[I];
    D := False;

    if (C = #$C3) and (I < Length(S)) then
    begin
      I := I + 1;
      D := True;
      case Ord(S[I]) of
        $A4: C := 'a';
        $B6: C := 'o';
        $BC: C := 'u';
        $84: C := 'A';
        $96: C := 'O';
        $9C: C := 'U';
      else
        C := '?';
        D := False;
      end;
    end;

    if (C < ' ') or (C > #127) then C := '?';

    L := L + C;
    Dots[Length(L)] := D;
    I := I + 1;
  end;
end;

(* Builds pixel row Y (0..7) of the current line in Row. *)
procedure BuildRow(Y: Integer);
var
  I, X: Integer;
  B: Byte;
begin
  FillChar(Row, 32, 0);

  if Length(L) <= MaxWide then
    X := 16 - Length(L)
  else
    X := (32 - Length(L)) div 2;

  for I := 1 to Length(L) do
  begin
    B := Mem[15360 + 8 * Ord(L[I]) + Y];          { character set in ROM }

    if Dots[I] and (Y = 0) then
      B := B or $24;

    if Length(L) <= MaxWide then
    begin
      Row[X] := Wide[B shr 4];
      Row[X + 1] := Wide[B and 15];
      X := X + 2;
    end
    else
    begin
      Row[X] := B;
      X := X + 1;
    end;
  end;
end;

(* Moves the screen up by Count pixel rows, using Row for the new ones. *)
procedure Scroll(Count: Integer);
var
  I, J: Integer;
begin
  for I := 1 to Count do
    if not Stop then
    begin
      for J := 1 to FramesPerRow do Inline($76);  { HALT }
      ScrollUp(Addr(Row));
      if KeyPressed then Stop := True;
    end;
end;

procedure ScrollEmpty(Count: Integer);
begin
  FillChar(Row, 32, 0);
  Scroll(Count);
end;

procedure ScrollLine;
var
  Y: Integer;
begin
  for Y := 0 to 7 do
  begin
    BuildRow(Y);
    Scroll(2);
  end;

  ScrollEmpty(LineGap);
end;

{ Plays the credits. Everything is black afterwards. }
procedure PlayCredits;
var
  I: Integer;
begin
  BlackScreen;

  for I := 0 to 767 do
    Mem[22528 + I] := Colors[I shr 5];

  Stop := False;

  Assign(T, CreditsFile);
  Reset(T);

  while not Eof(T) and not Stop do
  begin
    ReadLn(T, S);
    Decode;
    if Length(L) = 0 then ScrollEmpty(EmptyLine) else ScrollLine;
  end;

  Close(T);

  ScrollEmpty(192);                    { push everything out }

  if Stop then ReadKey;                { consume the key }
  TextColor(0);
  TextBackground(0);
  ClrScr;
end;
