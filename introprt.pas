{ Intro, used by intro.pas and movie.pas. Include layer0.pas before this and
  layer2.pas (if needed) only after it.

  PlayIntro "loads" the picture intro.scr (6912 bytes, normal SCREEN$ format)
  as if from tape, with border stripes, sound and the pulse lengths of the
  48K ROM. SPACE stops it (during the data).

  It then dissolves pixel by pixel into the Layer 2 picture intro.l2 (see
  intro_l2.py). Layer 2 is on top of the normal screen while doing so. }

const
  PictureFile = '../intro.scr';
  PictureFile2 = '../intro.l2';
  TapeName = 'AoC 2026  ';             { exactly 10 characters }

type
  Header = record
    Kind: Byte;
    Name: array[1..10] of Char;
    Size, Start, Unused: Integer;
  end;

var
  PicFile: File;
  Picture: array[0..6911] of Byte;
  Head: Header;
  Palette: array[0..255] of Byte;       { 128 colors of 2 bytes }
  Speed, Contention: Byte;
  OldPal, OldTrans, OldOrder, OldMode, OldShow: Byte;

procedure TapePilot(Count: Integer); register; external 'tape_pilot';
function TapeData(Src, Len, Dest: Integer): Integer; register; external 'tape_data';

procedure L2Store(Src, Offset, Page: Integer); register; external 'l2_store';
procedure L2Dissolve(PerFrame: Integer); register; external 'l2_dissolve';

{$l tape.asm}
{$l dissolve.asm}

{ Loads the Layer 2 picture into the (still invisible) Layer 2 memory }
procedure LoadLayer2;
var
  I: Integer;
begin
  Assign(PicFile, PictureFile2);
  Reset(PicFile);
  BlockRead(PicFile, Palette, 2);
  for I := 0 to 11 do
  begin
    BlockRead(PicFile, Picture, 32);         { 4096 bytes = 16 lines }
    L2Store(Addr(Picture), (I and 1) * 4096, 18 + I div 2);
  end;
  Close(PicFile);
end;

{ Switches on Layer 2 on top of the normal screen. Colors 0..127 come from
  the file, 128..255 are transparent. }
procedure ShowLayer2;
var
  I: Integer;
begin
  OldPal := GetNextReg($43);
  OldTrans := GetNextReg($14);
  OldOrder := GetNextReg($15);
  OldMode := GetNextReg($70);
  OldShow := GetNextReg($69);

  SetNextReg($43, OldPal and $0B or $54);    { second Layer 2 palette }
  SetNextReg($40, 0);
  for I := 0 to 255 do SetNextReg($44, Palette[I]);
  for I := 128 to 255 do
  begin
    SetNextReg($44, $E3);
    SetNextReg($44, 0);
  end;

  SetNextReg($14, $E3);                      { this color is transparent }
  SetNextReg($15, OldOrder and $E3);         { Layer 2 over ULA }
  SetNextReg($70, 0);                        { 256 x 192, 256 colors }
  SetNextReg($12, 9);                        { starting at page 18 }
  SetNextReg($16, 0);                        { not scrolled }
  SetNextReg($17, 0);
  SetNextReg($71, 0);
  SetNextReg($1C, 1);                        { full screen }
  SetNextReg($18, 0);
  SetNextReg($18, 255);
  SetNextReg($18, 0);
  SetNextReg($18, 191);
  SetNextReg($69, OldShow or $80);
end;

procedure HideLayer2;
begin
  SetNextReg($69, OldShow);
  SetNextReg($70, OldMode);
  SetNextReg($15, OldOrder);
  SetNextReg($14, OldTrans);
  SetNextReg($43, OldPal);
end;

{ Black screen (Layer 0), loads the two pictures from the card          }
procedure LoadIntro;
begin
  BlackScreen;
  LoadLayer2;

  Assign(PicFile, PictureFile);
  Reset(PicFile);
  BlockRead(PicFile, Picture, 54);           { 54 * 128 = 6912 }
  Close(PicFile);

end;

{ Plays the intro. The finished picture stays for Seconds seconds or until a
  key is pressed (0 = key only). Everything is black afterwards. }
procedure PlayIntro(Seconds: Integer);
var
  S: String[10];
  I: Integer;
  Ok: Boolean;
begin
  Head.Kind := 3;
  S := TapeName;
  for I := 1 to 10 do Head.Name[I] := S[I];
  Head.Size := 6912;
  Head.Start := 16384;
  Head.Unused := Integer($8000);

  Border(7);
  TextColor(0);
  TextBackground(7);
  ClrScr;

  { The timing must be right: 3.5 MHz, and the ULA must not slow us down }
  Speed := GetCpuSpeed;
  Contention := GetNextReg(8);
  SetCpuSpeed(0);
  SetNextReg(8, Contention or $40);

  Delay(2000);

  TapePilot(8063);
  Ok := TapeData(Addr(Head), 17, 0) = 1;
  Border(7);

  if Ok then
  begin
    GotoXY(1, 2);
    Write('Bytes: ', TapeName);
    Delay(1000);

    TapePilot(3223);
    Ok := TapeData(Addr(Picture), 6912, 16384) = 1;
  end;

  Border(0);
  SetNextReg(8, Contention);
  SetCpuSpeed(Speed);

  if Ok then
  begin
    Delay(2000);
    ShowLayer2;
    SetCpuSpeed(3);
    L2Dissolve(512);                   { 2.6 seconds }
    SetCpuSpeed(Speed);
  end;

  if Seconds = 0 then ReadKey else WaitSeconds(Seconds);

  { clear the ULA picture below Layer 2 first, or it flashes up once more     }
  Border(0);
  TextColor(0);
  TextBackground(0);
  ClrScr;
  if Ok then HideLayer2;
end;
