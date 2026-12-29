{ Shared by intro and credits: normal screen (Layer 0).                 }

procedure L0Enable; register; external 'l0_enable';

{$l layer0.asm}

{ Switches to Layer 0, all black }
procedure BlackScreen;
begin
  L0Enable;
  Border(0);
  TextColor(0);
  TextBackground(0);
  ClrScr;
end;

{ Back to black text on white }
procedure WhiteScreen;
begin
  Border(7);
  TextColor(0);
  TextBackground(7);
  ClrScr;
end;

{ Waits Seconds seconds, a key cuts it short }
procedure WaitSeconds(Seconds: Integer);
var
  I: Integer;
begin
  I := 50 * Seconds;
  while (I > 0) and not KeyPressed do
  begin
    Inline($76);                       { HALT }
    I := I - 1;
  end;
  if KeyPressed then ReadKey;
end;
