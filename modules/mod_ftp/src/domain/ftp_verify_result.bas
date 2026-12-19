Imports mod_tobject
Imports ftp_int64

Namespace ftp_verify_result

   ' Outcome of FtpClient.Verify. Matches = no difference found in the compared ranges;
   ' read CoversWholeFile to know whether every byte was compared or only samples.
   Class FtpVerifyResult
      Inherits TTObject

      ' False on a size difference or on the first differing byte.
      Matches As Boolean
      LocalSize As Int64
      RemoteSize As Int64
      ' Windows read back and compared.
      SamplesChecked As Integer
      BytesCompared As Int64
      ' True when every byte of the file was compared (small files).
      CoversWholeFile As Boolean
      ' True when the engine or server could not seek (REST refused or unsupported): only the first bytes were compared.
      LimitedByEngine As Boolean
      ' Offset of the first differing byte; -1 when none (also for size differences).
      MismatchOffset As Int64
      ' Human readable explanation (technical, English).
      Reason As String
      ElapsedMs As Long

      LocalPath As String
      RemotePath As String

      Sub New(pLocalPath As String, pRemotePath As String)
         MyBase.New()
         me.LocalPath = pLocalPath
         me.RemotePath = pRemotePath
         me.Matches = True
         me.LocalSize = FtpInt64.Zero()
         me.RemoteSize = FtpInt64.Zero()
         me.SamplesChecked = 0
         me.BytesCompared = FtpInt64.Zero()
         me.CoversWholeFile = False
         me.LimitedByEngine = False
         me.MismatchOffset = FtpInt64.FromLong(-1)
         me.Reason = ""
         me.ElapsedMs = 0
      End Sub

      Overrides Function ToString() As String
         With me.BuildLogger("FtpVerifyResult")
            .PropStr("Matches", CStr(me.Matches))
            .PropStr("LocalPath", me.LocalPath)
            .PropStr("RemotePath", me.RemotePath)
            .PropStr("Size", me.LocalSize.ToString() & "/" & me.RemoteSize.ToString())
            .PropStr("Samples", CStr(me.SamplesChecked))
            .PropStr("BytesCompared", me.BytesCompared.ToString())
            .PropStr("CoversWholeFile", CStr(me.CoversWholeFile))
            .PropStr("LimitedByEngine", CStr(me.LimitedByEngine))
            .PropStr("MismatchOffset", me.MismatchOffset.ToString())
            .PropStr("ElapsedMs", CStr(me.ElapsedMs))
            If me.Reason <> "" Then
               .PropStr("Reason", me.Reason)
            End If
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
