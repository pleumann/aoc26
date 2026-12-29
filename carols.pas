program Carols;

{ Plays ../carols.reg, carols2.reg or carols3.reg (made by music.py) on the
  three AY chips of the Next. Reads from the card while playing, one block
  every three frames. }

const
  AySelect = $FFFD;            { Select chip or register }
  AyData = $BFFD;              { Write value }

  Titles: array[1..14] of String[30] =
    ('Jingle Bells', 'Alle Jahre wieder', 'Deck the Halls', 'O Tannenbaum',
     'We Wish You a Merry Christmas', 'Stille Nacht',
     'God Rest Ye Merry, Gentlemen', 'O du froehliche',
     'In the Bleak Midwinter', 'Auld Lang Syne', 'Snowstorm',
     'Greensleeves', 'Good King Wenceslas',
     'Auld Lang Syne (punk)');

var
  F: File;
  Block: array[0..127] of Byte;
  Old: Byte;
  Song: Integer;
  Key: Char;

{ Writes the 3 * 11 registers of a frame, starting at Block[P] }
procedure PlayFrame(P: Integer);
var
  Chip, R: Integer;
begin
  for Chip := 0 to 2 do
  begin
    Port[AySelect] := $FF - Chip;      { both sides on, chips 1 to 3 }
    for R := 0 to 10 do
    begin
      Port[AySelect] := R;
      Port[AyData] := Block[P + R];
    end;
    P := P + 14;
  end;
end;

procedure PlaySong;
var
  I: Integer;
begin
  while not Eof(F) do
  begin
    BlockRead(F, Block, 1);
    if Block[126] <> Song then
    begin
      Song := Block[126];
      WriteLn(Titles[Song]);
    end;
    for I := 0 to 2 do
    begin
      Inline($76);                     { HALT: 50 frames per second }
      PlayFrame(42 * I);
    end;
    if KeyPressed then
    begin
      ReadKey;
      Exit;
    end;
  end;
end;

begin
  SetCpuSpeed(3);
  Old := GetNextReg(8);
  SetNextReg(8, Old and $DF or $02);   { three chips, ABC stereo }

  ClrScr;
  WriteLn('Christmas carols on three AYs');
  WriteLn('Press 1, 2 or 3 for the file.');
  repeat
    Key := ReadKey;
  until (Key >= '1') and (Key <= '3');
  WriteLn('Any key stops.');
  WriteLn;

  if Key = '1' then
    Assign(F, '../carols.reg')
  else if Key = '2' then
    Assign(F, '../carols2.reg')
  else
    Assign(F, '../carols3.reg');
  Reset(F);
  Song := 0;
  PlaySong;
  Close(F);

  FillChar(Block, 128, 0);             { Silence }
  PlayFrame(0);
  SetNextReg(8, Old);

  WriteLn;
  WriteLn('Done.');
  ReadKey;
end.
