Imports mod_tenum

Namespace ftp_enums

   Enun FtpItemKind
      File = "File"
      Directory = "Directory"
   End Enun

   Enun FtpTransferMode
      Binary = "Binary"
      Ascii = "Ascii"
   End Enun

   Enun FtpTransferDirection
      Upload = "Upload"
      Download = "Download"
   End Enun

   Enun FtpTransferStatus
      Completed = "Completed"
      Cancelled = "Cancelled"
      Skipped = "Skipped"
      Failed = "Failed"
   End Enun

   ' What to do when the destination already exists.
   Enun FtpOverwritePolicy
      Overwrite = "Overwrite"
      Skip = "Skip"
      Reject = "Reject"
   End Enun

   Enun FtpSecurityMode
      Plain = "Plain"
      ExplicitTls = "ExplicitTls"
      ImplicitTls = "ImplicitTls"
   End Enun

   Enun FtpErrorKind
      Unknown = "Unknown"
      InvalidArgument = "InvalidArgument"
      NotConnected = "NotConnected"
      ConnectionFailed = "ConnectionFailed"
      AuthenticationFailed = "AuthenticationFailed"
      NotFound = "NotFound"
      AlreadyExists = "AlreadyExists"
      PermissionDenied = "PermissionDenied"
      Timeout = "Timeout"
      Cancelled = "Cancelled"
      NotSupported = "NotSupported"
      TransferFailed = "TransferFailed"
      LocalIoFailed = "LocalIoFailed"
   End Enun

End Namespace
