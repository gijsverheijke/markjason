# The Apollo Program

The **Apollo Program** was NASA's third human spaceflight program, and the one that achieved its most ambitious goal: landing humans on the Moon. Between *1969* and *1972*, twelve astronauts walked on the lunar surface across six successful missions. The total cost was approximately `$25.4 billion` (1973 dollars), equivalent to roughly `$257 billion` today.

> "That's one small step for man, one giant leap for mankind."
> --- Neil Armstrong, July 20, 1969

### Key Objectives

1. Establish the technology to meet national interests in space
2. Achieve preeminence in space for the United States
3. Carry out a program of ***scientific exploration*** of the Moon
4. Develop human capability to work in the lunar environment

---

## Mission Summary

| Mission | Date | Crew | Notes |
|---------|------|------|-------|
| Apollo 1 | Feb 1967 | Grissom, White, Chaffee | Cabin fire during test; crew lost |
| Apollo 8 | Dec 1968 | Borman, Lovell, Anders | First crewed lunar orbit |
| Apollo 11 | Jul 1969 | Armstrong, Aldrin, Collins | **First Moon landing** |
| Apollo 13 | Apr 1970 | Lovell, Swigert, Haise | Aborted; "successful failure" |
| Apollo 15 | Jul 1971 | Scott, Worden, Irwin | First Lunar Rover use |
| Apollo 17 | Dec 1972 | Cernan, Evans, Schmitt | Last Moon mission |

## The Saturn V Rocket

The Saturn V remains the most powerful rocket ever successfully flown. Standing **110.6 meters** tall and weighing `2,970,000 kg` fully fueled, it generated `34.5 MN` of thrust at liftoff.

**First Stage (S-IC):** Five F-1 engines burning RP-1 kerosene and liquid oxygen. Each engine produced 6.7 MN of thrust --- more than the entire Space Shuttle system.

**Second Stage (S-II):** Five J-2 engines burning liquid hydrogen and LOX, providing `5.1 MN` combined.

**Third Stage (S-IVB):** A single J-2 engine for orbit insertion and the critical *trans-lunar injection* burn.

## Navigation & Computing

The Apollo Guidance Computer (AGC) was revolutionary for its time, though modest by modern standards:

| Specification | AGC | Modern Smartphone |
|--------------|-----|-------------------|
| Clock Speed | 2.048 MHz | ~3,000 MHz |
| RAM | 4 KB | ~8 GB |
| Storage | 72 KB (ROM) | ~256 GB |
| Weight | 32 kg | ~0.2 kg |

The flight software was written in **AGC Assembly Language**. Below is code that handled the infamous *1202 alarm* during Apollo 11's descent:

```assembly
# EXECUTIVE OVERFLOW - RESTART MONITOR
POODOO      INHINT              # Inhibit interrupts
            CA      Q           # Save return address
            TS      ALMESSION   # Store for alarm display
            TC      BANKCALL
            CADR    VAC5STOR    # Store VAC area
            INDEX   ALMESSION
            CAF     0
ABORT2      TC      BORTENT     # Branch to abort entry
```

The computer used a ~~magnetic core~~ **core rope memory** for its ROM, where the software was literally woven into the hardware by hand.

## Lunar Science

The Apollo missions returned **382 kilograms** of lunar samples. Key findings:

- The Moon and Earth share a common origin (supporting the **Giant Impact Hypothesis**)
- The lunar surface is covered in *regolith* --- fine soil from micrometeorite impacts
- Moonquakes occur regularly, some lasting over 10 minutes

### Sample Analysis Checklist

- [x] Basalt identification and dating
- [x] Regolith composition analysis
- [x] Solar wind particle capture
- [ ] Deep mantle sample recovery (never achieved)

## Legacy

The program employed over **400,000 people** and involved more than 20,000 companies. Technological spinoffs include water purification systems, freeze-dried food, and advances in integrated circuits. The phrase `"If we can put a man on the Moon..."` became a cultural benchmark for ambition.

---

*"We choose to go to the Moon in this decade and do the other things, not because they are easy, but because they are hard."* --- **John F. Kennedy**, 1962
