program WaveGen;

uses
  Forms,
  uMain in 'uMain.pas' {frmMain},
  uExpr in 'uExpr.pas',
  uFx in 'uFx.pas',
  uJson in 'uJson.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
