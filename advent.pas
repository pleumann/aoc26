var
  FrameCount: Byte absolute 23672;  (* Lowest byte of FRAMES, 50 per second *)
  LastUpdate: Byte;                 (* FrameCount at the last CounterDue *)

(* Prints a counter at the given position, right-aligned to Width characters
   (0 = left-aligned). NextZXOS briefly draws paper pixels in ink color on
   Layer 2, which flickers. So we wait for the next frame (Z80 HALT) and are
   done before the display reaches the text. *)
procedure ShowCounter(X, Y, Width: Integer; Value: Real);
var
  S: String[10];
begin
  Str(Value:Width:0, S);
  Inline($76);
  GotoXY(X, Y);
  Write(S);
end;

(* True at most every 10 frames. For loops: "if CounterDue then ShowCounter",
   plus a final ShowCounter after the loop. *)
function CounterDue: Boolean;
begin
  CounterDue := False;

  if ((FrameCount - LastUpdate) and 255) >= 10 then
  begin
    LastUpdate := FrameCount;
    CounterDue := True;
  end;
end;

procedure Title(S: String);
const
  Col: array[0..5] of Byte = (0, 2, 6, 4, 5, 0);
  Udg: array[0..7] of Byte = ($FE, $FC, $F8, $F0, $E0, $C0, $80, $00);
var
  I: Byte;
begin
  Mem[23675] := Lo(Addr(Udg));
  Mem[23676] := Hi(Addr(Udg));

  if Length(S) > 26 then S := Copy(S, 1, 26);
  while Length(S) < 26 do S := S + ' ';

  GotoXY(1, 1);
  BrightOn;
  TextColor(7);
  TextBackground(0);
  Write(S);

  for I := 0 to 4 do
  begin
    TextColor(Col[I]);
    TextBackground(Col[I + 1]);
    Write(Chr(144));
  end;

  TextBackground(0);
  Write(' ');

  BrightOff;
  TextColor(0);
  TextBackground(7);
  WriteLn;
end;

(* Opens a puzzle input for reading. The inputs live next to the .run
   directories, so Name is something like '../day04.txt'. If the file is
   missing, says so and ends the program. *)
procedure OpenInput(var T: Text; Name: String);
begin
  Assign(T, Name);
  {$i-}
  Reset(T);
  {$i+}

  if IOResult <> 0 then
  begin
    GotoXY(1, 4);
    WriteLn('Cannot open ', Name);
    WriteLn;
    WriteLn('Please put your puzzle input');
    WriteLn('there and start again.');
    ReadKey;
    Halt;
  end;
end;
