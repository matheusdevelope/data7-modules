Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception

Namespace ftp_connection_config

   ' Engine-neutral connection settings. Engine-specific knobs live in each engine's options class.
   Class FtpConnectionConfig
      Inherits TTObject

      Host As String
      Port As Integer
      UserName As String
      Password As String
      Passive As Boolean
      Security As FtpSecurityMode
      ConnectTimeoutMs As Long
      SendTimeoutMs As Long
      ReceiveTimeoutMs As Long
      ' Remote directory entered right after connecting ("" keeps the server default).
      InitialDirectory As String

      Sub New()
         MyBase.New()
         me.Defaults()
      End Sub

      Sub New(pHost As String, pUserName As String, pPassword As String, pPort As Integer = 21)
         MyBase.New()
         me.Defaults()
         me.Host = pHost
         me.UserName = pUserName
         me.Password = pPassword
         me.Port = pPort
      End Sub

      Sub New(pValue As FtpConnectionConfig)
         MyBase.New()
         me.Defaults()
         me.Assign(pValue)
      End Sub

      Private Sub Defaults()
         me.Host = ""
         me.Port = 21
         me.UserName = ""
         me.Password = ""
         me.Passive = True
         me.Security = FtpSecurityMode.Plain()
         me.ConnectTimeoutMs = 30000
         me.SendTimeoutMs = 60000
         me.ReceiveTimeoutMs = 60000
         me.InitialDirectory = ""
      End Sub

      Sub Assign(pValue As FtpConnectionConfig)
         If Assigned(pValue) Then
            me.Host = pValue.Host
            me.Port = pValue.Port
            me.UserName = pValue.UserName
            me.Password = pValue.Password
            me.Passive = pValue.Passive
            me.Security = pValue.Security
            me.ConnectTimeoutMs = pValue.ConnectTimeoutMs
            me.SendTimeoutMs = pValue.SendTimeoutMs
            me.ReceiveTimeoutMs = pValue.ReceiveTimeoutMs
            me.InitialDirectory = pValue.InitialDirectory
         End If
      End Sub

      Overrides Function Clone() As FtpConnectionConfig
         Clone = New FtpConnectionConfig(me)
      End Function

      Function IsAnonymous() As Boolean
         IsAnonymous = (Trim(me.UserName) = "") Or (LCase(Trim(me.UserName)) = "anonymous")
      End Function

      Function UsesTls() As Boolean
         UsesTls = Not me.Security.IsValue(FtpSecurityMode.Plain())
      End Function

      ' Throws FtpException(InvalidArgument) when the settings cannot be used.
      Sub Validate()
         If Trim(me.Host) = "" Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Validate", "", FtpErrors.HostRequired())
         End If
         If (me.Port <= 0) Or (me.Port > 65535) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "Validate", "", FtpErrors.PortInvalid(me.Port))
         End If
      End Sub

      Overrides Function ToString() As String
         Dim masked As String = ""
         If me.Password <> "" Then
            masked = "******"
         End If
         With me.BuildLogger("FtpConnectionConfig")
            .PropStr("Host", me.Host)
            .PropStr("Port", CStr(me.Port))
            .PropStr("UserName", me.UserName)
            .PropStr("Password", masked)
            .PropStr("Passive", CStr(me.Passive))
            .PropStr("Security", me.Security.AsString)
            .PropStr("InitialDirectory", me.InitialDirectory)
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
         me.Security = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
