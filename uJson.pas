unit uJson;

{ Minimal JSON reader / writer helpers for the preset manager.
  No external dependencies (works with Delphi 7 and newer). }

interface

uses
  SysUtils, Classes, Contnrs;

type
  EJsonError = class(Exception);

  TJsonKind = (jkNull, jkBool, jkNum, jkStr, jkArr, jkObj);

  TJsonValue = class
  private
    FNames: TStringList;     // member names (objects only)
    FItems: TObjectList;     // members / elements
  public
    Kind: TJsonKind;
    Num: Double;
    Str: string;
    Bool: Boolean;
    constructor Create(AKind: TJsonKind);
    destructor Destroy; override;
    procedure AddItem(const AName: string; AValue: TJsonValue);
    function Count: Integer;
    function Item(I: Integer): TJsonValue;
    function Find(const AName: string): TJsonValue;   // nil when missing
    function StrOf(const AName, ADefault: string): string;
    function NumOf(const AName: string; ADefault: Double): Double;
  end;

{ Parses S. Raises EJsonError on invalid input. The caller frees the result. }
function JsonParse(const S: string): TJsonValue;

{ "text" with all escapes, including the quotes }
function JsonQuote(const S: string): string;

{ number with '.' as decimal separator, no trailing zeros }
function JsonNum(V: Double): string;

implementation

const
  MaxDepth = 64;

{ TJsonValue }

constructor TJsonValue.Create(AKind: TJsonKind);
begin
  inherited Create;
  Kind := AKind;
  Num := 0;
  Bool := False;
  FNames := TStringList.Create;
  FItems := TObjectList.Create(True);
end;

destructor TJsonValue.Destroy;
begin
  FItems.Free;
  FNames.Free;
  inherited;
end;

procedure TJsonValue.AddItem(const AName: string; AValue: TJsonValue);
begin
  FNames.Add(AName);
  FItems.Add(AValue);
end;

function TJsonValue.Count: Integer;
begin
  Result := FItems.Count;
end;

function TJsonValue.Item(I: Integer): TJsonValue;
begin
  Result := TJsonValue(FItems[I]);
end;

function TJsonValue.Find(const AName: string): TJsonValue;
var
  I: Integer;
begin
  Result := nil;
  if Kind <> jkObj then
    Exit;
  for I := 0 to FNames.Count - 1 do
    if CompareText(FNames[I], AName) = 0 then
    begin
      Result := TJsonValue(FItems[I]);
      Exit;
    end;
end;

function TJsonValue.StrOf(const AName, ADefault: string): string;
var
  V: TJsonValue;
begin
  V := Find(AName);
  if (V <> nil) and (V.Kind = jkStr) then
    Result := V.Str
  else
    Result := ADefault;
end;

function TJsonValue.NumOf(const AName: string; ADefault: Double): Double;
var
  V: TJsonValue;
begin
  V := Find(AName);
  if (V <> nil) and (V.Kind = jkNum) then
    Result := V.Num
  else
    Result := ADefault;
end;

{ reader }

type
  TJsonReader = class
  private
    FText: string;
    FPos: Integer;
    procedure Fail(const Msg: string);
    procedure SkipWs;
    function ParseString: string;
    function ParseNumber: Double;
    function ParseValue(ADepth: Integer): TJsonValue;
  public
    constructor Create(const S: string);
    function ParseDocument: TJsonValue;
  end;

constructor TJsonReader.Create(const S: string);
begin
  inherited Create;
  FText := S;
  FPos := 1;
  // skip a UTF-8 byte order mark if the file has one
  if Copy(FText, 1, 3) = #$EF#$BB#$BF then
    FPos := 4;
end;

procedure TJsonReader.Fail(const Msg: string);
begin
  raise EJsonError.CreateFmt('%s (position %d)', [Msg, FPos]);
end;

procedure TJsonReader.SkipWs;
begin
  while (FPos <= Length(FText)) and (FText[FPos] in [#1..#32]) do
    Inc(FPos);
end;

function TJsonReader.ParseString: string;
var
  C: Char;
  Hex: string;
  Code, Err: Integer;
begin
  Result := '';
  Inc(FPos);                       // opening quote
  while True do
  begin
    if FPos > Length(FText) then
      Fail('Unterminated string');
    C := FText[FPos];
    Inc(FPos);
    if C = '"' then
      Exit;
    if C <> '\' then
    begin
      Result := Result + C;
      Continue;
    end;
    if FPos > Length(FText) then
      Fail('Bad escape');
    C := FText[FPos];
    Inc(FPos);
    case C of
      '"', '\', '/': Result := Result + C;
      'b': Result := Result + #8;
      'f': Result := Result + #12;
      'n': Result := Result + #10;
      'r': Result := Result + #13;
      't': Result := Result + #9;
      'u':
        begin
          Hex := Copy(FText, FPos, 4);
          if Length(Hex) < 4 then
            Fail('Bad \u escape');
          Val('$' + Hex, Code, Err);
          if Err <> 0 then
            Fail('Bad \u escape');
          Inc(FPos, 4);
          if Code < 256 then
            Result := Result + Chr(Code)
          else
            Result := Result + '?';
        end;
    else
      Fail('Bad escape');
    end;
  end;
end;

function TJsonReader.ParseNumber: Double;
var
  P0, Code: Integer;
  V: Double;
begin
  P0 := FPos;
  while (FPos <= Length(FText)) and
    (FText[FPos] in ['0'..'9', '+', '-', '.', 'e', 'E']) do
    Inc(FPos);
  if FPos = P0 then
    Fail('Unexpected character');
  Val(Copy(FText, P0, FPos - P0), V, Code);
  if Code <> 0 then
  begin
    FPos := P0;
    Fail('Bad number');
  end;
  Result := V;
end;

function TJsonReader.ParseValue(ADepth: Integer): TJsonValue;
var
  C: Char;
  Child: TJsonValue;
  Key: string;
begin
  if ADepth > MaxDepth then
    Fail('Nested too deep');
  SkipWs;
  if FPos > Length(FText) then
    Fail('Unexpected end of text');
  C := FText[FPos];
  Result := nil;

  if C = '{' then
  begin
    Result := TJsonValue.Create(jkObj);
    try
      Inc(FPos);
      SkipWs;
      if (FPos <= Length(FText)) and (FText[FPos] = '}') then
        Inc(FPos)
      else
        while True do
        begin
          SkipWs;
          if (FPos > Length(FText)) or (FText[FPos] <> '"') then
            Fail('Expected a member name');
          Key := ParseString;
          SkipWs;
          if (FPos > Length(FText)) or (FText[FPos] <> ':') then
            Fail('Expected ":"');
          Inc(FPos);
          Child := ParseValue(ADepth + 1);
          Result.AddItem(Key, Child);
          SkipWs;
          if FPos > Length(FText) then
            Fail('Unterminated object');
          if FText[FPos] = ',' then
            Inc(FPos)
          else if FText[FPos] = '}' then
          begin
            Inc(FPos);
            Break;
          end
          else
            Fail('Expected "," or "}"');
        end;
    except
      Result.Free;
      raise;
    end;
  end
  else if C = '[' then
  begin
    Result := TJsonValue.Create(jkArr);
    try
      Inc(FPos);
      SkipWs;
      if (FPos <= Length(FText)) and (FText[FPos] = ']') then
        Inc(FPos)
      else
        while True do
        begin
          Child := ParseValue(ADepth + 1);
          Result.AddItem('', Child);
          SkipWs;
          if FPos > Length(FText) then
            Fail('Unterminated array');
          if FText[FPos] = ',' then
            Inc(FPos)
          else if FText[FPos] = ']' then
          begin
            Inc(FPos);
            Break;
          end
          else
            Fail('Expected "," or "]"');
        end;
    except
      Result.Free;
      raise;
    end;
  end
  else if C = '"' then
  begin
    Result := TJsonValue.Create(jkStr);
    try
      Result.Str := ParseString;
    except
      Result.Free;
      raise;
    end;
  end
  else if Copy(FText, FPos, 4) = 'true' then
  begin
    Result := TJsonValue.Create(jkBool);
    Result.Bool := True;
    Inc(FPos, 4);
  end
  else if Copy(FText, FPos, 5) = 'false' then
  begin
    Result := TJsonValue.Create(jkBool);
    Inc(FPos, 5);
  end
  else if Copy(FText, FPos, 4) = 'null' then
  begin
    Result := TJsonValue.Create(jkNull);
    Inc(FPos, 4);
  end
  else
  begin
    Result := TJsonValue.Create(jkNum);
    try
      Result.Num := ParseNumber;
    except
      Result.Free;
      raise;
    end;
  end;
end;

function TJsonReader.ParseDocument: TJsonValue;
begin
  Result := ParseValue(0);
  try
    SkipWs;
    if FPos <= Length(FText) then
      Fail('Unexpected text after the JSON value');
  except
    Result.Free;
    raise;
  end;
end;

function JsonParse(const S: string): TJsonValue;
var
  R: TJsonReader;
begin
  R := TJsonReader.Create(S);
  try
    Result := R.ParseDocument;
  finally
    R.Free;
  end;
end;

{ writer helpers }

function JsonQuote(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8:  Result := Result + '\b';
      #9:  Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if C < #32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
  Result := Result + '"';
end;

function JsonNum(V: Double): string;
begin
  Str(V:0:6, Result);
  if Pos('.', Result) > 0 then
  begin
    while (Length(Result) > 1) and (Result[Length(Result)] = '0') do
      Delete(Result, Length(Result), 1);
    if Result[Length(Result)] = '.' then
      Delete(Result, Length(Result), 1);
  end;
  if Result = '-0' then
    Result := '0';
end;

end.
