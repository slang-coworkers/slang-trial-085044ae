// An explicit cast to `void` discards only the value: side effects of the
// operand expression must still happen.

//TEST:COMPARE_COMPUTE(filecheck-buffer=CHECK):-cpu -output-using-type
//TEST(compute, vulkan):COMPARE_COMPUTE(filecheck-buffer=CHECK):-vk -compute -output-using-type -emit-spirv-directly
//TEST(compute, vulkan):COMPARE_COMPUTE(filecheck-buffer=CHECK):-vk -compute -output-using-type -emit-spirv-via-glsl
//TEST(compute):COMPARE_COMPUTE(filecheck-buffer=CHECK):-cuda -compute -output-using-type
//TEST:SIMPLE(filecheck=SPIRV):-target spirv-asm -entry computeMain -stage compute
//TEST:SIMPLE(filecheck=SPIRV):-target spirv-asm -entry computeMain -stage compute -O0
//TEST:SIMPLE(filecheck=HLSL):-target hlsl -entry computeMain -stage compute
//TEST:SIMPLE(filecheck=METAL):-target metal -entry computeMain -stage compute
//TEST:SIMPLE(filecheck=WGSL):-target wgsl -entry computeMain -stage compute

enum Color : int
{
    Red = 1,
    Green = 2,
    Blue = 3
}

//TEST_INPUT:ubuffer(data=[3], stride=4):name=inputBuffer
RWStructuredBuffer<int> inputBuffer;

//TEST_INPUT:ubuffer(data=[0 0 0 0 0 0], stride=4):out,name=outputBuffer
RWStructuredBuffer<int> outputBuffer;

static const int kScale = 10;

int addOne(int v)
{
    (void)v;
    return v + 1;
}

int storeAndReturn(int index, int value)
{
    outputBuffer[index] = value;
    return value;
}

void ignore<T>(T value) {}

void discardOne(bool first, int a, int b)
{
    return first ? (void)a : (void)b;
}

void storeIgnoring<T>(T value, int index, int v)
{
    outputBuffer[index] = v;
}

[shader("compute")]
[numthreads(1, 1, 1)]
void computeMain()
{
    Color c = Color(inputBuffer[0]);
    (void)c;
    int x = int(c);
    (void)x;
    (void)kScale;
    (void)(x + kScale);
    ignore((void)x);
    discardOne(x > 0, x, kScale);

    outputBuffer[0] = x;
    outputBuffer[1] = addOne(x);

    // Each call below writes the buffer, so discarding its result must not
    // discard the call.
    (void)storeAndReturn(2, 7);
    ignore((void)storeAndReturn(3, 8));
    x > 0 ? (void)storeAndReturn(4, 9) : (void)storeAndReturn(4, -1);

    // Unlike the `ignore` calls, this call has an effect, so it keeps its
    // `void` argument alive until the compiler removes `void` parameters.
    storeIgnoring((void)x, 5, kScale);
}

// CHECK: type: int32_t
// CHECK-NEXT: 3
// CHECK-NEXT: 4
// CHECK-NEXT: 7
// CHECK-NEXT: 8
// CHECK-NEXT: 9
// CHECK-NEXT: 10

// SPIRV: OpEntryPoint GLCompute
// HLSL: storeAndReturn_0(int(2), int(7))
// HLSL: storeAndReturn_0(int(3), int(8))
// METAL: storeAndReturn_0(int(2), int(7),
// METAL: storeAndReturn_0(int(3), int(8),
// WGSL: storeAndReturn_0(i32(2), i32(7))
// WGSL: storeAndReturn_0(i32(3), i32(8))
