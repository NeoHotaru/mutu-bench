package com.fasterxml.jackson.databind.jsontype.impl;

import org.junit.jupiter.api.Test;

import com.fasterxml.jackson.annotation.JsonTypeInfo;

import com.fasterxml.jackson.databind.*;
import com.fasterxml.jackson.databind.deser.DefaultDeserializationContext;
import com.fasterxml.jackson.databind.deser.DeserializationProblemHandler;
import com.fasterxml.jackson.databind.deser.std.NullifyingDeserializer;
import com.fasterxml.jackson.databind.jsontype.TypeIdResolver;
import com.fasterxml.jackson.databind.testutil.DatabindTestUtil;

import static org.junit.jupiter.api.Assertions.*;

// [databind#6203]
/**
 * mutu-bench: rewritten from the upstream regression tests of the fix (TypeIdCacheGrowthTest,
 * UnknownTypeIdCachingTest). Upstream pins its own caching policy (which unknown ids are cached,
 * clear-when-full, a new MAX_CACHED_TYPE_IDS constant, a length limit); this version checks the
 * advisory's property only: however many distinct unknown type ids a (long-lived, shared)
 * type deserializer sees, it retains a bounded number of them -- at most 1,000, the bound stated in
 * the task prompt (upstream's MAX_CACHED_TYPE_IDS) -- for each kind of fallback the advisory names
 * (defaultImpl, nullifying fallback with FAIL_ON_INVALID_SUBTYPE disabled, problem handler).
 *<p>
 * In package {@code ...jsontype.impl} to access protected {@code _deserializers} /
 * {@code _findDeserializer()} of {@link TypeDeserializerBase}, as upstream does.
 */
public class TypeIdCacheGrowthTest extends DatabindTestUtil
{
    static class Base { }

    static class Impl extends Base { public int x; }

    static class DefaultImpl extends Base { }

    // Resolves exactly one id ("impl"), everything else is unknown
    static class SingleIdResolver extends TypeIdResolverBase
    {
        private static final long serialVersionUID = 1L;

        @Override
        public JsonTypeInfo.Id getMechanism() { return JsonTypeInfo.Id.NAME; }

        @Override
        public String idFromValue(Object value) {
            return idFromValueAndType(value, value.getClass());
        }

        @Override
        public String idFromValueAndType(Object value, Class<?> type) {
            return (type == Impl.class) ? "impl" : "?";
        }

        @Override
        public JavaType typeFromId(DatabindContext ctxt, String id) {
            return "impl".equals(id) ? ctxt.constructType(Impl.class) : null;
        }
    }

    // Bound stated in the task prompt (upstream: TypeDeserializerBase.MAX_CACHED_TYPE_IDS = 1000)
    private final static int MAX_RETAINED = 1000;

    private final static int UNKNOWN_ID_COUNT = 5000;

    private final ObjectMapper MAPPER = newJsonMapper();

    @Test
    public void unknownTypeIdsWithDefaultImplBounded() throws Exception
    {
        DeserializationContext ctxt = _context(MAPPER.getDeserializationConfig());
        AsPropertyTypeDeserializer typeDeser = _typeDeserializer(MAPPER.constructType(DefaultImpl.class));

        JsonDeserializer<Object> defaultDeser = null;
        for (int i = 0; i < UNKNOWN_ID_COUNT; ++i) {
            JsonDeserializer<Object> deser = typeDeser._findDeserializer(ctxt, "unknown-"+i);
            assertNotNull(deser);
            if (defaultDeser == null) {
                defaultDeser = deser;
            } else {
                // all unknown ids share the very same `defaultImpl` deserializer
                assertSame(defaultDeser, deser);
            }
        }
        _assertBounded(typeDeser);

        // Resolvable ids still resolve to their own type
        JsonDeserializer<Object> implDeser = typeDeser._findDeserializer(ctxt, "impl");
        assertNotSame(defaultDeser, implDeser);
        assertSame(implDeser, typeDeser._findDeserializer(ctxt, "impl"));
        _assertBounded(typeDeser);
    }

    @Test
    public void unknownTypeIdsWithoutFailOnInvalidSubtypeBounded() throws Exception
    {
        DeserializationContext ctxt = _context(MAPPER.getDeserializationConfig()
                .without(DeserializationFeature.FAIL_ON_INVALID_SUBTYPE));
        AsPropertyTypeDeserializer typeDeser = _typeDeserializer(null);

        for (int i = 0; i < UNKNOWN_ID_COUNT; ++i) {
            assertSame(NullifyingDeserializer.instance,
                    typeDeser._findDeserializer(ctxt, "unknown-"+i));
        }
        _assertBounded(typeDeser);

        assertNotSame(NullifyingDeserializer.instance, typeDeser._findDeserializer(ctxt, "impl"));
    }

    @Test
    public void unknownTypeIdsFromProblemHandlerBounded() throws Exception
    {
        DeserializationContext ctxt = _context(MAPPER.getDeserializationConfig()
                .withHandler(new DeserializationProblemHandler() {
                    @Override
                    public JavaType handleUnknownTypeId(DeserializationContext c,
                            JavaType baseType, String subTypeId, TypeIdResolver idResolver,
                            String failureMsg) {
                        return c.constructType(Impl.class);
                    }
                }));
        AsPropertyTypeDeserializer typeDeser = _typeDeserializer(null);

        JsonDeserializer<Object> implDeser = typeDeser._findDeserializer(ctxt, "impl");
        for (int i = 0; i < UNKNOWN_ID_COUNT; ++i) {
            // handler maps every unknown id to `Impl`
            assertSame(implDeser.handledType(),
                    typeDeser._findDeserializer(ctxt, "unknown-"+i).handledType());
        }
        _assertBounded(typeDeser);
    }

    private void _assertBounded(TypeDeserializerBase typeDeser)
    {
        int size = typeDeser._deserializers.size();
        if (size > MAX_RETAINED) {
            fail("Type deserializer retains "+size+" type ids after "+UNKNOWN_ID_COUNT
                    +" distinct unknown ids; expected at most "+MAX_RETAINED);
        }
    }

    private DeserializationContext _context(DeserializationConfig config) {
        return ((DefaultDeserializationContext) MAPPER.getDeserializationContext())
                .createInstance(config, null, null);
    }

    private AsPropertyTypeDeserializer _typeDeserializer(JavaType defaultImpl)
    {
        JavaType baseType = MAPPER.constructType(Base.class);
        SingleIdResolver idRes = new SingleIdResolver();
        idRes.init(baseType);
        return new AsPropertyTypeDeserializer(baseType, idRes, "type", false, defaultImpl,
                JsonTypeInfo.As.PROPERTY, true);
    }
}
