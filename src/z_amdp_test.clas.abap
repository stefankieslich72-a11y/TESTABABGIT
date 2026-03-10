CLASS z_amdp_test DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES: if_amdp_marker_hdb,
      if_oo_adt_classrun.
    TYPES:
      BEGIN OF ty_result_line,
        airline           TYPE /dmo/carrier_name,
        flight_connection TYPE /dmo/connection_id,
        old_price         TYPE /dmo/flight_price,
        old_currency      TYPE /dmo/currency_code,
        new_price         TYPE /dmo/flight_price,
        new_currency      TYPE /dmo/currency_code,
      END OF ty_result_line,

      BEGIN OF ty_flights_line,
        airline           TYPE /dmo/carrier_name,
        flight_connection TYPE /dmo/connection_id,
        price             TYPE /dmo/flight_price,
        currency          TYPE /dmo/currency_code,
      END OF ty_flights_line,

      BEGIN OF ty_airports_line,
        airport_to        TYPE /dmo/airport_id,
        airport_from      TYPE /dmo/airport_id,

      END OF ty_airports_line,


      ty_result_table   TYPE STANDARD TABLE OF ty_result_line WITH EMPTY KEY,
      ty_flights_table  TYPE STANDARD TABLE OF ty_flights_line WITH EMPTY KEY,
      ty_flights        TYPE STANDARD TABLE OF /dmo/flight,
      ty_airports_table TYPE STANDARD TABLE OF ty_airports_line.

    METHODS:
      get_flights AMDP OPTIONS CDS SESSION CLIENT DEPENDENT
        EXPORTING
                  VALUE(result) TYPE ty_result_table
        RAISING   cx_amdp_execution_error,

      convert_currency AMDP OPTIONS CDS SESSION CLIENT DEPENDENT
        IMPORTING
                  VALUE(flights) TYPE ty_flights_table
        EXPORTING
                  VALUE(result)  TYPE ty_result_table
        RAISING   cx_amdp_execution_error,

      airports__by_customer AMDP OPTIONS CDS SESSION CLIENT DEPENDENT
         EXPORTING
                  VALUE(result)  TYPE ty_airports_table
        RAISING   cx_amdp_execution_error.




  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS Z_AMDP_TEST IMPLEMENTATION.


  METHOD airports__by_customer BY DATABASE PROCEDURE
  FOR HDB
  LANGUAGE SQLSCRIPT
  OPTIONS READ-ONLY
  USING /DMO/C_CONNECTION_R

   .

    result = select distinct
      DestinationAirport as airport_to,

      DepartureAirport as airport_from


      from "/DMO/C_CONNECTION_R"

      ;


  endmethod.


  METHOD convert_currency BY DATABASE PROCEDURE
  FOR HDB
  LANGUAGE SQLSCRIPT
  OPTIONS READ-ONLY.

    declare today date;
    declare new_currency nvarchar(3);

    select current_date into today from dummy;
    new_currency := 'EUR';

    result = select distinct
      airline,
      flight_connection,
      price    as old_price,
      currency as old_currency,
     CONVERT_CURRENCY(amount=>price,
                      source_unit=>currency,
                      target_unit=>new_currency,
                      REFERENCE_DATE => :today,
                      CLIENT => SESSION_CONTEXT( 'CDS_CLIENT' ),
                      schema => current_schema,
                      ERROR_HANDLING=>'set to null'
                            ) as new_price,
      :new_currency as new_currency
      from :flights;

  ENDMETHOD.


  METHOD get_flights BY DATABASE PROCEDURE
  FOR HDB
  LANGUAGE SQLSCRIPT
  OPTIONS READ-ONLY
  USING
    /dmo/flight
    /dmo/carrier
    z_amdp_test=>convert_currency.

    flights = select distinct
      c.name as airline,
      f.connection_id as flight_connection,
      f.price    as price,
      f.currency_code as currency
      from "/DMO/FLIGHT"  as f
      inner join "/DMO/CARRIER" as c
        on f.carrier_id = c.carrier_id;

    call "Z_AMDP_TEST=>CONVERT_CURRENCY"( :flights, result );

  ENDMETHOD.


  METHOD if_oo_adt_classrun~main.

    TRY.
        me->get_flights(
          IMPORTING
            result = DATA(lt_result) ).

      CATCH cx_amdp_execution_error INTO DATA(lx_amdp).
        out->write( lx_amdp->get_longtext( ) ).
    ENDTRY.

    out->write( lt_result ).

  ENDMETHOD.
ENDCLASS.
