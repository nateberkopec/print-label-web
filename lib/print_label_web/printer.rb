# frozen_string_literal: true

require "socket"

module PrintLabelWeb
  class PrinterError < StandardError; end

  class Printer
    attr_reader :ip, :dry_run

    def initialize(ip:, port: 9100, dry_run: false, timeout: 10)
      @ip = ip
      @port = port.to_i
      @dry_run = dry_run
      @timeout = timeout
      @mutex = Mutex.new
    end

    def send_job(data)
      return {bytes: data.bytesize, dry_run: true} if @dry_run

      @mutex.synchronize do
        Socket.tcp(@ip, @port, connect_timeout: @timeout) do |sock|
          sock.write(data)
        end
      end
      {bytes: data.bytesize, dry_run: false}
    rescue SystemCallError, IOError, SocketError => e
      raise PrinterError, "Could not reach printer at #{@ip}:#{@port}: #{e.message}"
    end

    def reachable?(timeout: 1.5)
      return true if @dry_run

      Socket.tcp(@ip, @port, connect_timeout: timeout) { true }
    rescue SystemCallError, IOError, SocketError
      false
    end
  end
end
