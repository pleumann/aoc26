program Carols;

{ Plays carols.reg (made by music.py) on the three AY chips of the Next.
  Reads from the card while playing, one block every three frames. }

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

procedure Silence;
begin
  FillChar(Block, 128, 0);
  PlayFrame(0);
end;

{ Plays all songs. SPACE stops, any other key skips to the next song. }
procedure PlaySongs;
var
  I: Integer;
  Skip: Boolean;
begin
  Song := 0;
  Skip := False;
  while not Eof(F) do
  begin
    BlockRead(F, Block, 1);
    if Block[126] <> Song then
    begin
      Song := Block[126];
      WriteLn(Titles[Song]);
      Skip := False;
    end;
    if not Skip then
    begin
      for I := 0 to 2 do
      begin
        Inline($76);                   { HALT: 50 frames per second }
        PlayFrame(42 * I);
      end;
      if KeyPressed then
      begin
        if ReadKey = ' ' then Exit;
        Silence;
        Skip := True;
      end;
    end;
  end;
end;

begin
  SetCpuSpeed(3);
  Old := GetNextReg(8);
  SetNextReg(8, Old and $DF or $02);   { three chips, ABC stereo }

  ClrScr;
  WriteLn('Christmas carols on three AYs');
  WriteLn('SPACE stops, any other key');
  WriteLn('skips to the next song.');
  WriteLn;

  Assign(F, 'carols.reg');
  Reset(F);
  PlaySongs;
  Close(F);

  Silence;
  SetNextReg(8, Old);

  WriteLn;
  WriteLn('Done.');
  ReadKey;
end.
