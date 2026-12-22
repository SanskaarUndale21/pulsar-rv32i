# Lesson 4: Pipelining

## The laundry idea

Washing, drying and folding take an hour each. Doing one load completely before starting the next, four loads take 12 hours. If you start washing the second load as soon as the first moves to the dryer, four loads take 6 hours. Each load still takes 3 hours, but one finishes every hour.

A pipelined processor does the same with instructions.

## Five stages

| Stage | Job |
|---|---|
| IF | Fetch the instruction from memory |
| ID | Decode it and read its registers |
| EX | Compute |
| MEM | Get data back from memory |
| WB | Write the result to a register |

Registers between the stages hold each instruction's information as it moves along. In the ideal case five instructions are in progress and one finishes every cycle.

## The real thing

![pipeline](../docs/images/pipeline_diagram.png)

This was recorded from a simulation of this processor. Each row is an instruction and each column is a clock cycle. Read along a diagonal to see one instruction move forward.

It is not a perfect staircase. The red cells and the grey cells are moments when the overlap caused trouble. They are the subject of the next lesson.

**See it in the code:** the sections marked `ID / EX`, `EX / MEM` and `MEM / WB` in `rtl/pulsar_core.v` are the registers between stages.

Next: [Hazards](05-hazards.md)
