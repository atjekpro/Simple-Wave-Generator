program WaveGen;

uses
  Forms,
  uMain in 'uMain.pas' {frmMain},
  uExpr in 'uExpr.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
