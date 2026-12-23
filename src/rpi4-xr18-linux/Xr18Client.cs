using System.Net;
using System.Net.Sockets;

namespace Rpi4Xr18Linux;

// X-AIR OSC client: sends /xinfo and /meters/4 requests and stores 100 meter values.
sealed class Xr18Client : IDisposable
{
    public const int OscPort = 10024;

    static readonly byte[] XinfoRequest = "/xinfo\0\0"u8.ToArray();
    static readonly byte[] MetersRequest = "/meters\0,s\0\0/meters/4\0\0\0"u8.ToArray();

    readonly UdpClient udp;
    readonly IPEndPoint mixer;
    readonly byte[] receiveBuffer = new byte[4096];
    volatile bool meterDataSeen;

    public Xr18Client()
    {
        string ip = Environment.GetEnvironmentVariable("XR_MIXER_IP") ?? "192.168.0.2";
        mixer = new IPEndPoint(IPAddress.Parse(ip), OscPort);
        udp = new UdpClient();
        udp.Client.Bind(new IPEndPoint(IPAddress.Any, OscPort));
        udp.Client.ReceiveTimeout = 0;
    }

    public bool MeterDataSeen => meterDataSeen;

    public void SendRequests()
    {
        SendOsc(XinfoRequest);
        SendOsc(MetersRequest);
    }

    void SendOsc(byte[] payload)
    {
        try
        {
            udp.Send(payload, payload.Length, mixer);
        }
        catch (SocketException)
        {
        }
    }

    public void Poll()
    {
        while (udp.Available > 0)
        {
            int length;
            try
            {
                length = udp.Client.Receive(receiveBuffer);
            }
            catch (SocketException)
            {
                break;
            }
            HandlePacket(receiveBuffer.AsSpan(0, length));
        }
    }

    void HandlePacket(ReadOnlySpan<byte> data)
    {
        if (data.Length >= 8 && data[..6].SequenceEqual("/xinfo"u8))
        {
            return;
        }
        if (data.Length < 24)
            return;
        if (data[0] != (byte)'/' || data[1] != (byte)'m' || data[7] != (byte)'/' || data[8] != (byte)'4')
            return;
        if (data[12] != (byte)',' || data[13] != (byte)'b')
            return;

        int blobSize = (data[16] << 24) | (data[17] << 16) | (data[18] << 8) | data[19];
        if (blobSize < 8)
            return;
        int blob = 20;
        int count = data[blob] | (data[blob + 1] << 8) | (data[blob + 2] << 16) | (data[blob + 3] << 24);
        if (count <= 0)
            return;

        int available = Math.Min((data.Length - blob - 4) / 2, (blobSize - 4) / 2);
        int n = Math.Min(Math.Min(count, Meters.Count), available);
        if (n <= 0)
            return;

        Span<int> parsed = stackalloc int[Meters.Count];
        parsed.Fill(Meters.ValueMin);
        for (int i = 0; i < n; i++)
        {
            short v = (short)(data[blob + 4 + i * 2] | (data[blob + 4 + i * 2 + 1] << 8));
            parsed[i] = Math.Clamp((int)v, Meters.ValueMin, Meters.ValueMax);
        }
        Meters.Update(parsed);
        meterDataSeen = true;
    }

    public void Dispose() => udp.Dispose();
}
