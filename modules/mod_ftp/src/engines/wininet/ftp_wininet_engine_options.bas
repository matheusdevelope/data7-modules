Imports mod_tobject
Imports ftp_buffer

Namespace ftp_wininet_engine_options

   ' Options specific to FtpWinInetEngine (never visible to the core).
   Class FtpWinInetEngineOptions
      Inherits TTObject

      AgentName As String
      ' Text encoding used with "...A" WinINet APIs (65001 = UTF-8, 0 = system ANSI).
      CodePage As Long
      ' True = INTERNET_OPEN_TYPE_DIRECT; False = INTERNET_OPEN_TYPE_PRECONFIG (system proxy).
      UseDirectConnection As Boolean
      ' True = INTERNET_FLAG_RELOAD on listings and downloads (avoids stale WinINet cache).
      BypassCache As Boolean

      Sub New()
         MyBase.New()
         me.Defaults()
      End Sub

      Sub New(pValue As FtpWinInetEngineOptions)
         MyBase.New()
         me.Defaults()
         me.Assign(pValue)
      End Sub

      Sub Defaults()
         me.AgentName = "Data7.mod_ftp/1.0"
         me.CodePage = FtpBuffer.Utf8CodePage()
         me.UseDirectConnection = True
         me.BypassCache = True
      End Sub

      Sub Assign(pValue As FtpWinInetEngineOptions)
         If Assigned(pValue) Then
            me.AgentName = pValue.AgentName
            me.CodePage = pValue.CodePage
            me.UseDirectConnection = pValue.UseDirectConnection
            me.BypassCache = pValue.BypassCache
         End If
      End Sub

      Overrides Function Clone() As FtpWinInetEngineOptions
         Clone = New FtpWinInetEngineOptions(me)
      End Function

      Overrides Function ToString() As String
         With me.BuildLogger("FtpWinInetEngineOptions")
            .PropStr("AgentName", me.AgentName)
            .PropStr("CodePage", CStr(me.CodePage))
            .PropStr("UseDirectConnection", CStr(me.UseDirectConnection))
            .PropStr("BypassCache", CStr(me.BypassCache))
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
