{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if custom_schema_name is none -%}

        {{ default_schema }}

    {%- else -%}

        {#- If your project default schema is 'g05_silver', replace 'silver' with the custom schema ('bronze' or 'silver') -#}
        {{ default_schema | replace('_silver', '_' ~ custom_schema_name) | trim }}

    {%- endif -%}

{%- endmacro %}