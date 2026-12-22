"""Controller inputs and route checks independent of music timing."""


def verify_stop(path, control, end=7950):
    health = {}
    for line in path.read_text().splitlines():
        if line.startswith("H "):
            n, hp, _, sequence = map(int, line.split()[1:])
            health[n] = hp, sequence
    if control:
        commands = [
            int(line.split()[3], 16)
            for line in path.read_text().splitlines()
            if line.startswith("C 3852 ")
        ]
        if commands != [0x02000000, 0x12000000, 0x22000000]:
            raise ValueError("Expected the death sequence stop commands")
        if [health[n] for n in (3637, 3829, 3853)] != [(0, 1), (-30, 1), (-30, 2)]:
            raise ValueError("Unexpected health or sequence state")
    elif any(health[n][1] != 1 for n in range(3350, end + 1)):
        raise ValueError("SUB_00 stopped in the assisted run")


buttons = {5: 128, 62: 0, 95: 32784, 210: 0, 245: 128, 290: 0, 335: 32784, 525: 0}
