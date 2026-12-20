package com.retro.mymusic.my_music;

import java.math.BigInteger;
import java.util.Arrays;
import org.bouncycastle.crypto.agreement.jpake.*;

// Single-use exchange. Both participants bind proofs to the TLS pin and receiver nonce.
public final class ManualPairing {
    private final JPAKEParticipant participant;
    private final String remote;
    private BigInteger key;
    private int next = 1;

    public ManualPairing(String pin, String nonce, String digits, boolean sender) {
        if (!digits.matches("[0-9]{6}") || !pin.matches("[0-9a-f]{64}") ||
                !nonce.matches("[0-9a-f]{32}")) throw new IllegalArgumentException();
        String context = ":mymusic-v1:" + pin + ":" + nonce;
        remote = (sender ? "receive" : "send") + context;
        participant = new JPAKEParticipant((sender ? "send" : "receive") + context, digits.toCharArray());
    }

    private static String encode(BigInteger... values) {
        StringBuilder result = new StringBuilder();
        for (BigInteger v : values) {
            if (result.length() > 0) result.append('.');
            result.append(v.toString(16));
        }
        return result.toString();
    }

    public String produce(int round) {
        if (round != next) throw new IllegalStateException();
        switch (round) {
            case 1:
                JPAKERound1Payload a = participant.createRound1PayloadToSend();
                BigInteger[] x = a.getKnowledgeProofForX1(), y = a.getKnowledgeProofForX2();
                return encode(a.getGx1(), a.getGx2(), x[0], x[1], y[0], y[1]);
            case 2:
                JPAKERound2Payload b = participant.createRound2PayloadToSend();
                BigInteger[] proof = b.getKnowledgeProofForX2s();
                return encode(b.getA(), proof[0], proof[1]);
            case 3:
                key = participant.calculateKeyingMaterial();
                return encode(participant.createRound3PayloadToSend(key).getMacTag());
            default: throw new IllegalStateException();
        }
    }

    public void accept(int round, String message) throws Exception {
        if (round != next || message.length() > 4800) throw new IllegalArgumentException();
        String[] fields = message.split("\\.", -1);
        if (fields.length != (round == 1 ? 6 : round == 2 ? 3 : 1)) throw new IllegalArgumentException();
        BigInteger[] v = new BigInteger[fields.length];
        for (int i=0; i<v.length; i++) {
            if (!fields[i].matches(round == 3 ? "-?[0-9a-f]{1,64}" : "[0-9a-f]{1,768}"))
                throw new IllegalArgumentException();
            v[i] = new BigInteger(fields[i], 16);
        }
        switch (round) {
            case 1:
                participant.validateRound1PayloadReceived(new JPAKERound1Payload(remote,
                    v[0], v[1], Arrays.copyOfRange(v,2,4), Arrays.copyOfRange(v,4,6)));
                break;
            case 2:
                participant.validateRound2PayloadReceived(new JPAKERound2Payload(remote,
                    v[0], Arrays.copyOfRange(v,1,3)));
                break;
            case 3:
                participant.validateRound3PayloadReceived(new JPAKERound3Payload(remote, v[0]), key);
                key = null;
                break;
            default: throw new IllegalStateException();
        }
        next++;
    }
}
