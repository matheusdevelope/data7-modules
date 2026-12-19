Imports mod_tobject

' Technical messages used by the core (English). UI text belongs to the consumer.
Namespace ftp_errors

   Class FtpErrors
      Inherits TTObject

      Shared Function EngineRequired() As String
         EngineRequired = "FtpClient requires an FtpEngine instance."
      End Function

      Shared Function ConfigRequired() As String
         ConfigRequired = "FtpClient requires an FtpConnectionConfig instance."
      End Function

      Shared Function SessionRequired() As String
         SessionRequired = "FTP service requires an FtpSession instance."
      End Function

      Shared Function LocalFileSystemRequired() As String
         LocalFileSystemRequired = "FTP transfer requires an FtpLocalFileSystem instance."
      End Function

      Shared Function HostRequired() As String
         HostRequired = "FTP host is required."
      End Function

      Shared Function PortInvalid(pPort As Integer) As String
         PortInvalid = "FTP port is invalid: " & CStr(pPort)
      End Function

      Shared Function PathRequired() As String
         PathRequired = "Path is required."
      End Function

      Shared Function NotConnected() As String
         NotConnected = "FTP session is not connected."
      End Function

      Shared Function NotSupported(pOperation As String, pEngineName As String) As String
         NotSupported = "Operation " & pOperation & " is not supported by engine " & pEngineName & "."
      End Function

      Shared Function TlsNotSupported(pEngineName As String) As String
         TlsNotSupported = "Engine " & pEngineName & " does not support FTP over TLS."
      End Function

      Shared Function LocalFileNotFound(pPath As String) As String
         LocalFileNotFound = "Local file not found: " & pPath
      End Function

      Shared Function LocalFolderNotFound(pPath As String) As String
         LocalFolderNotFound = "Local folder not found: " & pPath
      End Function

      Shared Function LocalOpenFailed(pPath As String) As String
         LocalOpenFailed = "Could not open local file: " & pPath
      End Function

      Shared Function LocalReadFailed(pPath As String) As String
         LocalReadFailed = "Could not read local file: " & pPath
      End Function

      Shared Function LocalWriteFailed(pPath As String) As String
         LocalWriteFailed = "Could not write local file: " & pPath
      End Function

      Shared Function LocalExists(pPath As String) As String
         LocalExists = "Local file already exists: " & pPath
      End Function

      Shared Function RemoteExists(pPath As String) As String
         RemoteExists = "Remote file already exists: " & pPath
      End Function

      Shared Function RemoteNotFound(pPath As String) As String
         RemoteNotFound = "Remote path not found: " & pPath
      End Function

      Shared Function RemoteNotDirectory(pPath As String) As String
         RemoteNotDirectory = "Remote path is not a directory: " & pPath
      End Function

      Shared Function ChunkSizeInvalid(pSize As Long) As String
         ChunkSizeInvalid = "Chunk size must be between 1 KB and 256 MB: " & CStr(pSize)
      End Function

      Shared Function ChunkTargetInvalid(pMs As Long) As String
         ChunkTargetInvalid = "Chunk target time must be between 50 and 10000 ms: " & CStr(pMs)
      End Function

      Shared Function RetriesInvalid(pCount As Integer) As String
         RetriesInvalid = "MaxRetries must be between 0 and 100: " & CStr(pCount)
      End Function

      Shared Function RetryDelayInvalid(pMs As Long) As String
         RetryDelayInvalid = "RetryDelayMs must be between 0 and 600000 ms: " & CStr(pMs)
      End Function

      Shared Function VerifySampleSizeInvalid(pSize As Long) As String
         VerifySampleSizeInvalid = "Verify SampleSize must be between 1 and 16777216 bytes: " & CStr(pSize)
      End Function

      Shared Function VerifySampleCountInvalid(pCount As Integer) As String
         VerifySampleCountInvalid = "Verify SampleCount must be between 1 and 1024: " & CStr(pCount)
      End Function

      Shared Function VerifyNeedsStreaming(pEngineName As String) As String
         VerifyNeedsStreaming = "Verify reads remote byte ranges and needs a streaming engine (" & pEngineName & " has none)."
      End Function

      Shared Function TransferCancelled(pPath As String) As String
         TransferCancelled = "Transfer cancelled: " & pPath
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
