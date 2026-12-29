program PiTest;

{$i nextpi.pas}

var
  S, Cmd: String;

procedure Run(Cmd: String);
begin
  WriteLn('> ', Cmd);
  PiExec(Cmd);
  while PiReadLn(S) do WriteLn(S);
  if PiError then WriteLn('Pi does not answer.');
end;

begin
  ClrScr;
  WriteLn('Looking for the Pi...');

  if PiInit then
  begin
    Run('uname -a');
    Run('ls');
    Run('echo one;sleep 3;echo two');
    Run('seq 1 200 | tail -n 5');
    Run('whoami;pwd;ls -ld /ram;which python3');

    WriteLn('Your commands, empty line = end');
    repeat
      Write('$ ');
      ReadLn(Cmd);
      if Length(Cmd) > 0 then Run(Cmd);
    until (Length(Cmd) = 0) or PiError;
  end
  else
    WriteLn('No Pi found.');

  WriteLn('Press any key.');
  ReadKey;
end.
