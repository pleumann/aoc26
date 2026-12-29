program Day11Fpc;

{ Free Pascal version of day11.pas (Process2 only): Int64 instead of BigInt,
  dynamic array instead of a fixed upper limit. Each interval carries a
  counter; after each rule the intervals are made disjoint. }

type
  ShortStr = String[15];
  StrArray = array[1..15] of ShortStr;

  (* Numeric interval, upper end is exclusive. Count = how many start
     values end up on each value in [Lower, Upper). *)
  Interval = record
    Lower, Upper: Int64;
    Count: Int64;
  end;

  (* Sweep event for Normalize: Delta is added to the running count at Pos. *)
  Event = record
    Pos, Delta: Int64;
  end;

var
  T: Text;
  S: String;
  Target: Int64;

  Intervals: array of Interval;
  NumIntervals: LongInt;
  I: LongInt;
  Hits: Int64;

(* C := intersection of A and B. Returns False if the intersection is empty
   (C.Lower >= C.Upper then). C may be the same variable as A or B. *)
function Intersect(var A, B, C: Interval): Boolean;
begin
  if A.Lower > B.Lower then C.Lower := A.Lower else C.Lower := B.Lower;
  if A.Upper < B.Upper then C.Upper := A.Upper else C.Upper := B.Upper;
  Intersect := C.Lower < C.Upper;
end;

(* Splits S at (multiple) spaces into Parts[1..Count]. At most 15 parts
   of up to 15 chars each; extra parts are ignored, longer ones truncated. *)
procedure SplitStr(S: String; var Parts: StrArray; var Count: Integer);
var
  I, Start: Integer;
begin
  Count := 0;
  I := 1;
  while (I <= Length(S)) and (Count < 15) do
  begin
    while (I <= Length(S)) and (S[I] = ' ') do I := I + 1;
    if I <= Length(S) then
    begin
      Start := I;
      while (I <= Length(S)) and (S[I] <> ' ') do I := I + 1;
      Count := Count + 1;
      Parts[Count] := Copy(S, Start, I - Start);
    end;
  end;
end;

(* Applies one rule to all intervals. "acc = acc + X" shifts, "acc = X - acc"
   mirrors. With a condition, each interval is split into the part that
   satisfies it (transformed) and the rest (unchanged). If both parts are
   non-empty, the rest stays in place and the transformed part is appended
   at the end; otherwise the one non-empty part stays in place. *)
procedure Process2(S: String);
var
  A: StrArray;
  N: Integer;
  I, Count: LongInt;
  Temp, Cond: Int64;
  Negate: Boolean;
  Match, Rest, M, R: Interval;

  (* Applies the rule's arithmetic to X. *)
  procedure Apply(var X: Interval);
  var
    Old: Int64;
  begin
    if Negate then
    begin
      (* Temp - [L, U) = (Temp - U, Temp - L] = [Temp - U + 1, Temp - L + 1) *)
      Old := X.Upper;
      X.Upper := Temp - X.Lower + 1;
      X.Lower := Temp - Old + 1;
    end
    else
    begin
      X.Lower := X.Lower + Temp;
      X.Upper := X.Upper + Temp;
    end;
  end;

begin
  SplitStr(S, A, N);

  // Arithmetic: acc = acc + Temp, acc = Temp + acc or acc = Temp - acc -----
  if A[3] = 'acc' then
  begin
    Val(A[5], Temp);
    if A[4] = '-' then Temp := -Temp;
    Negate := False;
  end
  else
  begin
    Val(A[3], Temp);
    Negate := A[4] = '-';
  end;

  { Check N: A[6..] may still hold parts of the previous line }
  if (N >= 9) and (A[6] = 'if') then
  begin
    // Condition, intervals may be split --------------------------------------
    Val(A[9], Cond);
    if A[8] = '<' then
    begin
      Match.Lower := Low(Int64); Match.Upper := Cond;
      Rest.Lower := Cond;        Rest.Upper := High(Int64);
    end
    else
    begin
      Cond := Cond + 1;
      Match.Lower := Cond;       Match.Upper := High(Int64);
      Rest.Lower := Low(Int64);  Rest.Upper := Cond;
    end;

    { Only the intervals that existed before this rule }
    Count := NumIntervals;
    for I := 0 to Count - 1 do
      if Intersect(Intervals[I], Match, M) then
      begin
        M.Count := Intervals[I].Count;
        Apply(M);
        if Intersect(Intervals[I], Rest, R) then
        begin
          if NumIntervals >= Length(Intervals) then
            SetLength(Intervals, 2 * Length(Intervals));
          R.Count := Intervals[I].Count;
          Intervals[I] := R;
          Intervals[NumIntervals] := M;
          Inc(NumIntervals);
        end
        else
          Intervals[I] := M;
      end;
  end
  else
  begin
    // No condition, just adjust existing intervals ---------------------------
    for I := 0 to NumIntervals - 1 do
      Apply(Intervals[I]);
  end;
end;

(* Makes the intervals disjoint by a sweep over all endpoints: each interval
   adds its Count at Lower and removes it at Upper. Between two consecutive
   endpoints the running sum is the count of that piece. Pieces with count 0
   are dropped, adjacent pieces with the same count are merged. The result is
   sorted by Lower. *)
procedure Normalize;
var
  E: array of Event;
  N, I, J, K: LongInt;
  X: Event;
  Acc: Int64;
begin
  N := 2 * NumIntervals;
  SetLength(E, N);
  for I := 0 to NumIntervals - 1 do
  begin
    E[2 * I].Pos := Intervals[I].Lower;
    E[2 * I].Delta := Intervals[I].Count;
    E[2 * I + 1].Pos := Intervals[I].Upper;
    E[2 * I + 1].Delta := -Intervals[I].Count;
  end;

  { Insertion sort by Pos; there are only a few hundred events }
  for I := 1 to N - 1 do
  begin
    X := E[I];
    J := I - 1;
    while (J >= 0) and (E[J].Pos > X.Pos) do
    begin
      E[J + 1] := E[J];
      Dec(J);
    end;
    E[J + 1] := X;
  end;

  { At most N - 1 pieces }
  if Length(Intervals) < N then SetLength(Intervals, N);

  K := 0;
  Acc := 0;
  for I := 0 to N - 2 do
  begin
    Acc := Acc + E[I].Delta;
    if (E[I + 1].Pos > E[I].Pos) and (Acc > 0) then
    begin
      if (K > 0) and (Intervals[K - 1].Upper = E[I].Pos)
                 and (Intervals[K - 1].Count = Acc) then
        Intervals[K - 1].Upper := E[I + 1].Pos
      else
      begin
        Intervals[K].Lower := E[I].Pos;
        Intervals[K].Upper := E[I + 1].Pos;
        Intervals[K].Count := Acc;
        Inc(K);
      end;
    end;
  end;

  NumIntervals := K;
end;

begin
  Assign(T, ParamStr(1));
  Reset(T);

  Target := 2026;
  { Far outside all input numbers (< 10^15), but small enough that 155
    shifts/mirrors by at most 10^15 each cannot overflow 2^63 }
  SetLength(Intervals, 1024);
  Intervals[0].Lower := -1000000000000000000;
  Intervals[0].Upper := 1000000000000000000;
  Intervals[0].Count := 1;
  NumIntervals := 1;

  while not Eof(T) do
  begin
    ReadLn(T, S);
    if S <> '' then
    begin
      Process2(S);
      Normalize;
      WriteLn(NumIntervals:10, '  ', S);
    end;
  end;

  Close(T);

  WriteLn(NumIntervals, ' intervals');

  { Intervals are disjoint now, so at most one contains Target }
  Hits := 0;
  for I := 0 to NumIntervals - 1 do
    if (Intervals[I].Lower <= Target) and (Target < Intervals[I].Upper) then
      Hits := Hits + Intervals[I].Count;

  WriteLn(Hits, ' start values end up on 2026');
end.
