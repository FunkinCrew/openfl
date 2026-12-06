package openfl.display3D;

import lime.graphics.bgfx.BGFXDynamicIndexBuffer;
import lime.graphics.bgfx.BGFXIndexBuffer;
import lime.graphics.bgfx.BGFXTransientIndexBuffer;
import lime.graphics.opengl.GLBuffer;
import lime.utils.ArrayBufferView;
import lime.utils.UInt16Array;
import openfl.Vector;
import openfl.utils.ByteArray;

/**
	IndexBuffer3D is used to represent lists of vertex indices comprising graphic elements
	retained by the graphics subsystem.

	Indices managed by an IndexBuffer3D object may be used to select vertices from a
	vertex stream. Indices are 16-bit unsigned integers. The maximum allowable index
	value is 65535 (0xffff). The graphics subsystem does not retain a reference to
	vertices provided to this object. Data uploaded to this object may be modified or
	discarded without affecting the stored values.

	IndexBuffer3D cannot be instantiated directly. Create instances by using
	`context3D.createIndexBuffer()`
**/
@:access(openfl.display3D.Context3D)
@:access(openfl.display.Stage)
@:final class IndexBuffer3D
{
	@:noCompletion private var __context:Context3D;
	@:noCompletion private var __memoryUsage:Int = -1;
	@:noCompletion private var __numIndices:Int;
	@:noCompletion private var __tempUInt16Array:UInt16Array;
	@:noCompletion private var __usage:Context3DBufferUsage;
	@:noCompletion private var __id:GLBuffer;
	@:noCompletion private var __idbh:BGFXIndexBufferHandle;
	@:noCompletion private var __lastFrameId:Int = -1;
	@:noCompletion private var __transientData:ArrayBufferView;
	@:noCompletion private var __transientHandle:BGFXTransientIndexBuffer;
	@:noCompletion private var __transientDataLength:Int = -1;
	@:noCompletion private var __skipTransient:Bool = false;
	@:noCompletion private var __transientDynamic(get, never):Bool;

	@:noCompletion private function new(context3D:Context3D, numIndices:Int, bufferUsage:Context3DBufferUsage)
	{
		__context = context3D;
		__numIndices = numIndices;

		if (!__context.isBGFX)
		{
			var gl = __context.gl;
			__id = gl.createBuffer();
		}

		__usage = bufferUsage;
	}

	/**
		Free all native GPU resources associated with this object. No `upload()` calls
		on this object will work and using the object in rendering will also fail.
	**/
	public function dispose():Void
	{
		if (__context.isBGFX)
		{
			var bgfx = __context.bgfx;
			switch (__idbh)
			{
				case Static(idb):
					bgfx.destroyIndexBuffer(idb);
				case Dynamic(didb):
					bgfx.destroyDynamicIndexBuffer(didb);
				case Transient(_, _):
					// bgfx clears those internally at the end of the frame
			}
		}
		else
		{
			var gl = __context.gl;
			gl.deleteBuffer(__id);
		}
	}

	/**
		Store in the graphics subsystem vertex indices.

		@param	data	a ByteArray containing index data. Each index is represented by
		16-bits (two bytes) in the array. The number of bytes in data should be
		`byteArrayOffset` plus two times count.
		@param	byteArrayOffset	offset, in bytes, into the data ByteArray from where to
		start reading.
		@param	startOffset	The index in this IndexBuffer3D object of the first index to
		be loaded in this IndexBuffer3D object. A value for `startIndex` not equal to zero
		may be used to load a sub-region of the index data.
		@param	count	The number of indices represented by data.
		@throws	TypeError	kNullPointerError when data is null.
		@throws	RangeError	kBadInputSize when any of `count`, `byteArrayOffset`, or
		`startOffset` is less than 0, or if `byteArrayOffset` is greater than or equal
		to the length of data, or if two times count plus `byteArrayOffset` is greater
		than the length of data, or if `startOffset + count` is greater than `numIndices`
		given in `context3D.createIndexBuffer()`.
		@throws	Error	3768: The Stage3D API may not be used during background execution.
	**/
	public function uploadFromByteArray(data:ByteArray, byteArrayOffset:Int, startOffset:Int, count:Int):Void
	{
		var offset = byteArrayOffset + startOffset * 2;
		uploadFromTypedArray(new UInt16Array(data.toArrayBuffer(), offset, count));
	}

	/**
		Store in the graphics subsystem vertex indices.

		@param	data	an ArrayBufferView containing index data. Each index is represented by
		16-bits (two bytes) in the array.
		@param	byteLength	The number of bytes to read.
	**/
	public function uploadFromTypedArray(data:ArrayBufferView, byteLength:Int = -1):Void
	{
		if (data == null) return;

		if (__context.isBGFX)
		{
			var bgfx = __context.bgfx;

			if (__transientDynamic && !__skipTransient && __uploadTransient(data, byteLength))
			{
				__lastFrameId = __context.__frameId;
				return;
			}

			var mem = bgfx.copy(data);
			var reupload = __lastFrameId == __context.__frameId;

			if (__idbh != null)
			{
				switch (__idbh)
				{
					case Transient(_, _):
						__idbh = null;
						__transientData = null;
						__transientDataLength = -1;
					default:
				}
			}

			switch (__usage)
			{
				case STATIC_DRAW:
					if (__idbh != null)
					{
						switch (__idbh)
						{
							case Static(idb): bgfx.destroyIndexBuffer(idb);
							case Dynamic(didb): bgfx.destroyDynamicIndexBuffer(didb);
							case Transient(_, _):
								// bgfx clears those internally at the end of the frame
						}

						__idbh = null;
					}

					__idbh = Static(bgfx.createIndexBuffer(mem));

				case DYNAMIC_DRAW:
					if (__idbh != null)
					{
						switch (__idbh)
						{
							case Dynamic(didb):
								if (!reupload)
								{
									bgfx.updateDynamicIndexBuffer(didb, 0, mem);
								}
								else
								{
									__context.__buffersReset.push(() -> __context.bgfx.destroyDynamicIndexBuffer(didb));
									__idbh = Dynamic(bgfx.createDynamicIndexBufferMem(mem, bgfx.BUFFER_ALLOW_RESIZE));
								}
							default:
						}
					}
					else
					{
						__idbh = Dynamic(bgfx.createDynamicIndexBufferMem(mem, bgfx.BUFFER_ALLOW_RESIZE));
					}
			}

			__lastFrameId = __context.__frameId;
		}
		else
		{
			var gl = __context.gl;
			var usage = (__usage == Context3DBufferUsage.DYNAMIC_DRAW) ? gl.DYNAMIC_DRAW : gl.STATIC_DRAW;
			__context.__bindGLElementArrayBuffer(__id);

			if (__memoryUsage == data.byteLength) gl.bufferSubData(gl.ELEMENT_ARRAY_BUFFER, 0, data);
			else
				gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, data, usage);
		}

		__memoryUsage = data.byteLength;
	}

	/**
		Store in the graphics subsystem vertex indices.

		@param	data	a vector of vertex indices. Only the low 16 bits of each index
		value are used. The length of the vector must be greater than or equal to count.
		@param	startOffset	The index in this IndexBuffer3D object of the first index to
		be loaded. A value for startOffset not equal to zero may be used to load a
		sub-region of the index data.
		@param	count	The number of indices in `data`.
		@throws	TypeError	kNullPointerError when `data` is `null`.
		@throws	RangeError	kBadInputSize when `count is less than 0 or greater than the
		length of `data`, or when `startOffset + count` is greater than `numIndices`
		given in `context3D.createIndexBuffer()`.
		@throws	Error	3768: The Stage3D API may not be used during background execution.
	**/
	public function uploadFromVector(data:Vector<UInt>, startOffset:Int, count:Int):Void
	{
		// TODO: Optimize more

		if (data == null) return;

		var length = startOffset + count;
		var existingUInt16Array = __tempUInt16Array;

		if (__tempUInt16Array == null || __tempUInt16Array.length < count)
		{
			__tempUInt16Array = new UInt16Array(count);

			if (existingUInt16Array != null)
			{
				__tempUInt16Array.set(existingUInt16Array);
			}
		}

		for (i in startOffset...length)
		{
			__tempUInt16Array[i - startOffset] = data[i];
		}

		uploadFromTypedArray(__tempUInt16Array);
	}

	/**
		Store in the graphics subsystem vertex indices.

		@param	data	an array of vertex indices. Only the low 16 bits of each index
		value are used. The length of the array must be greater than or equal to count.
		@param	startOffset	The index in this IndexBuffer3D object of the first index to
		be loaded. A value for startOffset not equal to zero may be used to load a
		sub-region of the index data.
		@param	count	The number of indices in `data`.
		@throws	TypeError	kNullPointerError when `data` is `null`.
		@throws	RangeError	kBadInputSize when `count is less than 0 or greater than the
		length of `data`, or when `startOffset + count` is greater than `numIndices`
		given in `context3D.createIndexBuffer()`.
		@throws	Error	3768: The Stage3D API may not be used during background execution.
	**/
	public function uploadFromArray(data:Array<UInt>, startOffset:Int, count:Int):Void
	{
		// TODO: Optimize more

		if (data == null) return;

		var length = startOffset + count;
		var existingUInt16Array = __tempUInt16Array;

		if (__tempUInt16Array == null || __tempUInt16Array.length < count)
		{
			__tempUInt16Array = new UInt16Array(count);

			if (existingUInt16Array != null)
			{
				__tempUInt16Array.set(existingUInt16Array);
			}
		}

		for (i in startOffset...length)
		{
			__tempUInt16Array[i - startOffset] = data[i];
		}

		uploadFromTypedArray(__tempUInt16Array);
	}

	@:noCompletion private function __uploadTransient(data:ArrayBufferView, byteLength:Int = -1):Bool
	{
		var bgfx = __context.bgfx;

		var bytes = byteLength >= 0 ? byteLength : data.byteLength;
		var indexCount = bytes >> 1;

		if (indexCount <= 0) return false;
		if (bgfx.getAvailTransientIndexBuffer(indexCount, false) < indexCount) return false;

		var tib = bgfx.allocTransientIndexBuffer(indexCount, false, __transientHandle);
		__transientHandle = tib;
		tib.data = data;

		__idbh = Transient(tib, __context.__frameId);
		__transientData = data;
		__transientDataLength = byteLength;
		__numIndices = indexCount;
		__memoryUsage = bytes;

		return true;
	}

	@:noCompletion private function __prepareForDraw():Void
	{
		switch (__idbh)
		{
			case Transient(_, frameId) if (frameId != __context.__frameId):
				__idbh = null;

				if (__transientData == null) return;

				var data = __transientData;
				var length = __transientDataLength;
				__transientData = null;
				__transientDataLength = -1;

				__skipTransient = true;
				uploadFromTypedArray(data, length);
				__skipTransient = false;
			default:
		}
	}

	@:noCompletion private inline function get___transientDynamic():Bool
	{
		#if openfl_bgfx_no_transient_dynamic
		return false;
		#else
		return __usage == Context3DBufferUsage.DYNAMIC_DRAW;
		#end
	}
}

// to hold either transient, static or dynamic buffer in one field
enum BGFXIndexBufferHandle
{
	Static(idb:BGFXIndexBuffer);
	Dynamic(didb:BGFXDynamicIndexBuffer);
	Transient(tib:BGFXTransientIndexBuffer, frameId:Int);
}
