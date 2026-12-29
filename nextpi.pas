(**
 * Talks to the Pi Zero of the ZX Spectrum Next via its serial console.
 *
 *   if PiInit then
 *   begin
 *     PiExec('ls /ram');
 *     while PiReadLn(S) do WriteLn(S);
 *   end;
 *
 * Needs a shell waiting at 115200 baud, but no special scripts on the Pi.
 * Commands are sent as "printf '\002';COMMAND;printf '\004'", so the output
 * is what comes between the characters #2 and #4. The echo of the command and
 * the prompt are outside and get ignored.
 *
 * Limits: No "#" comment or "&" at the end of a command. Commands should not
 * read from the keyboard. The Next buffers only 512 characters, so
 * long outputs must be read without long breaks.
 *)

{$ifndef SYS_ZXNEXT}
  {$error ZX Spectrum Next required.}
{$endif}

const
  PiStatus = $133B;      (* Read: bit 0 = data waiting, bit 1 = send buffer full *)
  PiSend   = $133B;      (* Write: send a byte *)
  PiData   = $143B;      (* Read: received byte, write: baud rate *)
  PiSelect = $153B;
  PiFrame  = $163B;

  PiBegin  = 2;          (* Marks begin and end of a command's output *)
  PiEnd    = 4;

  PiPilot  = 16;         (* Width of the pilot stripes, in polls of the port *)

  PiTimeout: Integer = 30;   (* Seconds without any data, 600 at most *)

  PiFlash: Boolean = False;  (* Border stripes like loading from tape: pilot
                                while waiting, data for each byte *)

  (* 115200 baud for each video timing (Next register $11) *)
  PiBaud: array[0..7] of Integer = (243, 248, 256, 260, 269, 278, 286, 234);

var
  PiFrames: Integer absolute 23672;   (* FRAMES, 50 per second *)
  PiError: Boolean;      (* Pi did not answer in time, cleared by PiInit *)
  PiBusy: Boolean;       (* Output of the last command not completely read *)

(* Sets the border color for a byte. Control characters are white, because the
   line feed after the echo and the marks are followed by longer pauses. *)
procedure PiStripe(B: Byte);
begin
  if B < 32 then B := 7;
  Port[254] := B and 7;
end;

(* Waits for the next byte. Sets PiError and returns -1 if none arrives. *)
function PiGetByte: Integer;
var
  Start: Integer;
  B, Count, Color: Byte;
begin
  PiGetByte := -1;
  Start := PiFrames;
  Count := 0;
  Color := 2;

  while (Port[PiStatus] and 1) = 0 do
  begin
    Count := Count + 1;
    if PiFlash and (Count = PiPilot) then
    begin
      Port[254] := Color;
      Color := 7 - Color;        (* Red <-> cyan *)
      Count := 0;
    end;

    if PiFrames - Start > 50 * PiTimeout then
    begin
      PiError := True;
      Exit;
    end;
  end;

  B := Port[PiData];
  if PiFlash then PiStripe(B);
  PiGetByte := B;
end;

(* Sends a byte. Sets PiError if the send buffer stays full. *)
procedure PiPutByte(B: Byte);
var
  Start: Integer;
begin
  Start := PiFrames;

  while (Port[PiStatus] and 2) <> 0 do
    if PiFrames - Start > 50 * PiTimeout then
    begin
      PiError := True;
      Exit;
    end;

  Port[PiSend] := B;
  if PiFlash then PiStripe(B);
end;

procedure PiPutStr(S: String);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if not PiError then PiPutByte(Ord(S[I]));
end;

(* Skips everything up to and including the given byte. *)
procedure PiSkipTo(Mark: Integer);
var
  B: Integer;
begin
  repeat
    B := PiGetByte;
  until (B = Mark) or PiError;
end;

(* Skips everything that arrives during the given number of frames. *)
procedure PiSkipFrames(Count: Integer);
var
  Start: Integer;
  Dummy: Byte;
begin
  Start := PiFrames;
  while PiFrames - Start < Count do
    Dummy := Port[PiData];
end;

(* Runs a command on the Pi. Returns as soon as it has started, use PiReadLn
   to get the output. Skips unread output of the previous command, that is,
   waits for its end. Does nothing if PiError is set. *)
procedure PiExec(Cmd: String);
begin
  if PiBusy and not PiError then PiSkipTo(PiEnd);
  if PiError then Exit;

  PiPutStr('printf ''\002'';');
  PiPutStr(Cmd);
  PiPutStr(';printf ''\004''');
  PiPutByte(13);

  if not PiError then PiSkipTo(PiBegin);
  PiBusy := not PiError;
end;

(* Gets the next line of the output. False means there are no more lines or
   the Pi did not answer in time (see PiError). Lines with more than 255
   characters are split. S must be a full String, the compiler does not check
   that. Tabs become spaces, other control characters are
   dropped. *)
function PiReadLn(var S: String): Boolean;
var
  B, Len: Integer;
  Done: Boolean;
begin
  Len := 0;
  Done := PiError or not PiBusy;
  PiReadLn := False;

  while not Done do
  begin
    B := PiGetByte;
    if B = 9 then B := 32;

    if B >= 32 then
    begin
      Len := Len + 1;
      S[Len] := Chr(B);
    end;

    if (B = 10) or (Len = 255) then
    begin
      PiReadLn := True;
      Done := True;
    end
    else if B = PiEnd then
    begin
      PiReadLn := Len > 0;       (* Last line may come without a line feed *)
      PiBusy := False;
      Done := True;
    end
    else if PiError then
      Done := True;
  end;

  S[0] := Chr(Len);
end;

(* Connects to the Pi and aborts whatever is running there. False if there is
   no shell answering, which takes about 6 seconds to find out. *)
function PiInit: Boolean;
var
  Attempt, Timeout, Baud: Integer;
begin
  PiInit := False;

  Port[PiSelect] := $40;         (* Pi, not ESP *)
  Port[PiFrame] := $38;          (* 8N1 with flow control, like .pisend *)
  SetNextReg($A0, $30);          (* Connect UART to the Pi's GPIO pins *)

  Baud := PiBaud[GetNextReg($11) and 7];
  Port[PiData] := Baud and 127;
  Port[PiData] := (Baud shr 7) or 128;

  Timeout := PiTimeout;
  PiTimeout := 2;
  Attempt := 0;

  repeat
    PiError := False;
    PiBusy := False;

    PiPutByte(3);                (* Ctrl-C *)
    PiPutByte(13);
    PiSkipFrames(10);

    PiExec(':');                 (* Does nothing, but we get the marks *)
    if not PiError then PiSkipTo(PiEnd);

    PiBusy := False;
    Attempt := Attempt + 1;
  until (Attempt = 3) or not PiError;

  PiTimeout := Timeout;
  PiInit := not PiError;
end;
