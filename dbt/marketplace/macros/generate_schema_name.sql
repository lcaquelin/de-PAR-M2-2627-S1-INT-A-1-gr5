{#-
    Lands each layer in its own dataset. The profile's dataset is g05_silver:
    a model with +schema: gold goes to g05_gold, and +schema: silver stays in
    g05_silver. Without this macro, dbt would glue the two names together and
    build g05_silver_gold.
-#}
{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}

        {{ default_schema }}

    {%- else -%}

        {{ default_schema | replace('_silver', '_' ~ custom_schema_name) | trim }}

    {%- endif -%}

{%- endmacro %}
