unit uExpr;

{ Expression evaluator ala GoldWave.
  Variables : t (time, s), n (sample index), N (total samples), T (1/rate), pi,
              x, y, f (user constants)
  Operators : + - * / % ^ < >  and ( )
  Functions : sin cos tan asin acos atan sinh cosh tanh sqrt abs sgn log ln exp
              db idb step int rand limit }

interface

uses
  SysUtils, Math, Contnrs;

type
  EExprError = class(Exception);

  TNodeKind = (nkNum, nkTime, nkIndex, nkTotal, nkDt, nkX, nkY, nkF, nkNeg, nkBin, nkFunc);
  TBinOp = (boAdd, boSub, boMul, boDiv, boMod, boPow, boLt, boGt);
  TFuncId = (fnSin, fnCos, fnTan, fnAsin, fnAcos, fnAtan, fnSinh, fnCosh, fnTanh,
    fnSqrt, fnAbs, fnSgn, fnLog, fnLn, fnExp, fnDb, fnIdb, fnStep, fnInt,
    fnRand, fnLimit);

  TNode = class
  public
    Kind: TNodeKind;
    Value: Double;
    Op: TBinOp;
    Func: TFuncId;
    Left, Right: TNode;
  end;

  TExpression = class
  private
    FNodes: TObjectList;
    FRoot: TNode;
    FText: string;
    FPos: Integer;
    FT, FN, FTotal, FDt: Double;
    procedure Fail(const Msg: string);
    function Peek: Char;
    function CharAt(I: Integer): Char;
    function NewNode(AKind: TNodeKind): TNode;
    function NewBin(AOp: TBinOp; L, R: TNode): TNode;
    function ParseCompare: TNode;
    function ParseAdd: TNode;
    function ParseTerm: TNode;
    function ParseUnary: TNode;
    function ParsePower: TNode;
    function ParsePrimary: TNode;
    function EvalNode(Node: TNode): Double;
  public
    UserX, UserY, UserF: Double;   // user constants x, y, f (like GoldWave)
    constructor Create;
    destructor Destroy; override;
    procedure Parse(const AText: string);
    function Eval(T, N, Total, Dt: Double): Double;
  end;

implementation

const
  FuncNames: array[TFuncId] of string = (
    'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh',
    'sqrt', 'abs', 'sgn', 'log', 'ln', 'exp', 'db', 'idb', 'step', 'int',
    'rand', 'limit');

{ TExpression }

constructor TExpression.Create;
begin
  inherited Create;
  UserX := 0;
  UserY := 0;
  UserF := 0;
  FNodes := TObjectList.Create(True);
end;

destructor TExpression.Destroy;
begin
  FNodes.Free;
  inherited;
end;

procedure TExpression.Fail(const Msg: string);
begin
  raise EExprError.CreateFmt('%s (position %d)', [Msg, FPos]);
end;

function TExpression.CharAt(I: Integer): Char;
begin
  if (I >= 1) and (I <= Length(FText)) then
    Result := FText[I]
  else
    Result := #0;
end;

function TExpression.Peek: Char;
begin
  while CharAt(FPos) in [#1..#32] do
    Inc(FPos);
  Result := CharAt(FPos);
end;

function TExpression.NewNode(AKind: TNodeKind): TNode;
begin
  Result := TNode.Create;
  Result.Kind := AKind;
  FNodes.Add(Result);
end;

function TExpression.NewBin(AOp: TBinOp; L, R: TNode): TNode;
begin
  Result := NewNode(nkBin);
  Result.Op := AOp;
  Result.Left := L;
  Result.Right := R;
end;

procedure TExpression.Parse(const AText: string);
begin
  FNodes.Clear;
  FRoot := nil;
  FText := AText;
  FPos := 1;
  if Trim(AText) = '' then
    Fail('Expression is empty');
  FRoot := ParseCompare;
  if Peek <> #0 then
    Fail('Unexpected character "' + Peek + '"');
end;

function TExpression.ParseCompare: TNode;
var
  R: TNode;
  C: Char;
begin
  Result := ParseAdd;
  while True do
  begin
    C := Peek;
    if (C <> '<') and (C <> '>') then
      Break;
    Inc(FPos);
    R := ParseAdd;
    if C = '<' then
      Result := NewBin(boLt, Result, R)
    else
      Result := NewBin(boGt, Result, R);
  end;
end;

function TExpression.ParseAdd: TNode;
var
  R: TNode;
  C: Char;
begin
  Result := ParseTerm;
  while True do
  begin
    C := Peek;
    if (C <> '+') and (C <> '-') then
      Break;
    Inc(FPos);
    R := ParseTerm;
    if C = '+' then
      Result := NewBin(boAdd, Result, R)
    else
      Result := NewBin(boSub, Result, R);
  end;
end;

function TExpression.ParseTerm: TNode;
var
  R: TNode;
  C: Char;
begin
  Result := ParseUnary;
  while True do
  begin
    C := Peek;
    if (C <> '*') and (C <> '/') and (C <> '%') then
      Break;
    Inc(FPos);
    R := ParseUnary;
    case C of
      '*': Result := NewBin(boMul, Result, R);
      '/': Result := NewBin(boDiv, Result, R);
    else
      Result := NewBin(boMod, Result, R);
    end;
  end;
end;

function TExpression.ParseUnary: TNode;
var
  Inner: TNode;
begin
  case Peek of
    '-':
      begin
        Inc(FPos);
        Inner := ParseUnary;
        Result := NewNode(nkNeg);
        Result.Left := Inner;
      end;
    '+':
      begin
        Inc(FPos);
        Result := ParseUnary;
      end;
  else
    Result := ParsePower;
  end;
end;

function TExpression.ParsePower: TNode;
var
  E: TNode;
begin
  Result := ParsePrimary;
  if Peek = '^' then
  begin
    Inc(FPos);
    E := ParseUnary;          // right associative, allows 2^-1
    Result := NewBin(boPow, Result, E);
  end;
end;

function TExpression.ParsePrimary: TNode;
var
  C: Char;
  Start, Code: Integer;
  S, Name: string;
  D: Double;
  Arg: TNode;
  Id, FoundId: TFuncId;
  Found: Boolean;
begin
  C := Peek;

  // number
  if C in ['0'..'9', '.'] then
  begin
    Start := FPos;
    while CharAt(FPos) in ['0'..'9', '.'] do
      Inc(FPos);
    if CharAt(FPos) in ['e', 'E'] then
      if (CharAt(FPos + 1) in ['0'..'9']) or
         ((CharAt(FPos + 1) in ['+', '-']) and (CharAt(FPos + 2) in ['0'..'9'])) then
      begin
        Inc(FPos, 2);
        while CharAt(FPos) in ['0'..'9'] do
          Inc(FPos);
      end;
    S := Copy(FText, Start, FPos - Start);
    Val(S, D, Code);            // Val is locale independent ('.' decimal)
    if Code <> 0 then
    begin
      FPos := Start;
      Fail('Invalid number "' + S + '"');
    end;
    Result := NewNode(nkNum);
    Result.Value := D;
    Exit;
  end;

  // parentheses
  if C = '(' then
  begin
    Inc(FPos);
    Result := ParseCompare;
    if Peek <> ')' then
      Fail('")" expected');
    Inc(FPos);
    Exit;
  end;

  // identifier: variable, constant or function
  if C in ['a'..'z', 'A'..'Z', '_'] then
  begin
    Start := FPos;
    while CharAt(FPos) in ['a'..'z', 'A'..'Z', '0'..'9', '_'] do
      Inc(FPos);
    Name := Copy(FText, Start, FPos - Start);

    if Peek = '(' then
    begin
      Found := False;
      FoundId := fnSin;
      for Id := Low(TFuncId) to High(TFuncId) do
        if SameText(Name, FuncNames[Id]) then
        begin
          Found := True;
          FoundId := Id;
          Break;
        end;
      if not Found then
      begin
        FPos := Start;
        Fail('Unknown function "' + Name + '"');
      end;
      Inc(FPos);                // (
      Arg := ParseCompare;
      if Peek <> ')' then
        Fail('")" expected');
      Inc(FPos);
      Result := NewNode(nkFunc);
      Result.Func := FoundId;
      Result.Left := Arg;
      Exit;
    end;

    // variables are case sensitive (t/T, n/N), like GoldWave
    if Name = 't' then
      Result := NewNode(nkTime)
    else if Name = 'n' then
      Result := NewNode(nkIndex)
    else if Name = 'N' then
      Result := NewNode(nkTotal)
    else if Name = 'T' then
      Result := NewNode(nkDt)
    else if Name = 'x' then
      Result := NewNode(nkX)
    else if Name = 'y' then
      Result := NewNode(nkY)
    else if Name = 'f' then
      Result := NewNode(nkF)
    else if SameText(Name, 'pi') then
    begin
      Result := NewNode(nkNum);
      Result.Value := Pi;
    end
    else
    begin
      FPos := Start;
      Fail('Unknown variable "' + Name + '"');
    end;
    Exit;
  end;

  if C = #0 then
    Fail('Unexpected end of expression')
  else
    Fail('Unexpected character "' + C + '"');
  Result := nil;
end;

function TExpression.EvalNode(Node: TNode): Double;
var
  A, B: Double;
begin
  case Node.Kind of
    nkNum:   Result := Node.Value;
    nkTime:  Result := FT;
    nkIndex: Result := FN;
    nkTotal: Result := FTotal;
    nkDt:    Result := FDt;
    nkX:     Result := UserX;
    nkY:     Result := UserY;
    nkF:     Result := UserF;
    nkNeg:   Result := -EvalNode(Node.Left);
    nkBin:
      begin
        A := EvalNode(Node.Left);
        B := EvalNode(Node.Right);
        case Node.Op of
          boAdd: Result := A + B;
          boSub: Result := A - B;
          boMul: Result := A * B;
          boDiv: if B = 0 then Result := 0 else Result := A / B;
          boMod: if B = 0 then Result := 0 else Result := A - B * Int(A / B);
          boPow: Result := Power(A, B);
          boLt:  if A < B then Result := 1 else Result := 0;
          boGt:  if A > B then Result := 1 else Result := 0;
        else
          Result := 0;
        end;
      end;
    nkFunc:
      begin
        A := EvalNode(Node.Left);
        case Node.Func of
          fnSin:   Result := Sin(A);
          fnCos:   Result := Cos(A);
          fnTan:   Result := Tan(A);
          fnAsin:  Result := ArcSin(A);
          fnAcos:  Result := ArcCos(A);
          fnAtan:  Result := ArcTan(A);
          fnSinh:  Result := Sinh(A);
          fnCosh:  Result := Cosh(A);
          fnTanh:  Result := Tanh(A);
          fnSqrt:  if A < 0 then Result := 0 else Result := Sqrt(A);
          fnAbs:   Result := Abs(A);
          fnSgn:   Result := Sign(A);
          fnLog:   if A <= 0 then Result := 0 else Result := Log10(A);
          fnLn:    if A <= 0 then Result := 0 else Result := Ln(A);
          fnExp:   Result := Exp(A);
          fnDb:    if A = 0 then Result := -200 else Result := 20 * Log10(Abs(A));
          fnIdb:   Result := Power(10, A / 20);
          fnStep:  if A >= 0 then Result := 1 else Result := 0;
          fnInt:   Result := Int(A);
          fnRand:  Result := Random * A;
          fnLimit:
            if A > 1 then Result := 1
            else if A < -1 then Result := -1
            else Result := A;
        else
          Result := 0;
        end;
      end;
  else
    Result := 0;
  end;
end;

function TExpression.Eval(T, N, Total, Dt: Double): Double;
begin
  FT := T;
  FN := N;
  FTotal := Total;
  FDt := Dt;
  try
    Result := EvalNode(FRoot);
  except
    on EMathError do
      Result := 0;
  end;
end;

end.
