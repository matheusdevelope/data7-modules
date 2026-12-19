Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_connection_config
Imports ftp_engine
Imports ftp_engine_capabilities

Namespace ftp_session

   ' Connection lifecycle over an engine. Does not own the config; owns the engine only when pOwnsEngine is True.
   Class FtpSession
      Inherits TTObject

      Private _config As FtpConnectionConfig
      Private _engine As FtpEngine
      Private _ownsEngine As Boolean

      Sub New(pConfig As FtpConnectionConfig, pEngine As FtpEngine, pOwnsEngine As Boolean)
         MyBase.New()
         If Not Assigned(pConfig) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Session", "", FtpErrors.ConfigRequired())
         End If
         If Not Assigned(pEngine) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Session", "", FtpErrors.EngineRequired())
         End If
         me._config = pConfig
         me._engine = pEngine
         me._ownsEngine = pOwnsEngine
      End Sub

      Function Config() As FtpConnectionConfig
         Config = me._config
      End Function

      Function Engine() As FtpEngine
         Engine = me._engine
      End Function

      Function Capabilities() As FtpEngineCapabilities
         Capabilities = me._engine.Capabilities()
      End Function

      Function EngineName() As String
         EngineName = me._engine.Name()
      End Function

      Sub Connect()
         me._config.Validate()
         If me._config.UsesTls() And (Not me._engine.Capabilities().SupportsTls) Then
            Throw New FtpException(FtpErrorKind.NotSupported(), "Connect", "", FtpErrors.TlsNotSupported(me._engine.Name()))
         End If
         If me._engine.IsConnected() Then
            me._engine.Disconnect()
         End If
         me._engine.Connect(me._config)
         If Trim(me._config.InitialDirectory) <> "" Then
            me._engine.ChangeDirectory(me._config.InitialDirectory)
         End If
      End Sub

      Sub Disconnect()
         If me._engine.IsConnected() Then
            me._engine.Disconnect()
         End If
      End Sub

      Function IsConnected() As Boolean
         IsConnected = me._engine.IsConnected()
      End Function

      Sub EnsureConnected(pOperation As String)
         If Not me._engine.IsConnected() Then
            Throw New FtpException(FtpErrorKind.NotConnected(), pOperation, "", FtpErrors.NotConnected())
         End If
      End Sub

      Overrides Sub Dispose()
         If Assigned(me._engine) Then
            Try
               me.Disconnect()
            Catch ex As Exception
            End Try
            If me._ownsEngine Then
               me._engine.Free()
            End If
         End If
         me._engine = Null
         me._config = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
